# WordMaster AI tutor setup

The mobile AI tutor calls the `word-coach` Supabase Edge Function. The OpenAI credential is read only by the server function and must never be added to Flutter source, app assets, or a committed environment file.

## Deploy

1. Create or select the Supabase project for WordMaster.
2. Set the Edge Function secrets in the Supabase project:
   - `OPENAI_API_KEY`: the server-side OpenAI API key.
   - `OPENAI_MODEL`: optional model name; defaults to `gpt-4.1-mini`.
3. Link the local Supabase project and apply the migrations, including the AI quota table:
   `supabase link --project-ref YOUR_PROJECT_REF`
   `supabase db push`
4. Deploy the function:
   `supabase functions deploy word-coach`
5. Build the Flutter app with the project URL and publishable key:
   `flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY`
6. Enable the authentication provider(s) used by the app and sign in. The tutor rejects requests without a verified user session.

## Request contract

POST to `word-coach` with:
```json
{
  "word": "although",
  "level": "B1",
  "mode": "explain"
}
```

- `word`: required string, 1–80 characters.
- `level`: A1, A2, B1, B2, C1, or C2.
- `mode`: `explain`, `examples`, or `practice`.
- Success response: `{"answer":"...","model":"..."}`.

## Security and operations

- The function verifies the Supabase user JWT before calling the model.
- The OpenAI API key is never sent to the mobile client.
- Input length and supported modes/levels are validated server-side.
- Responses are capped at 550 tokens.
- A database-backed server quota limits each authenticated user to 30 requests per day. The quota migration must be applied before deploying the function.
- Configure provider spending limits and operational monitoring before public release.
- The AI feature is unavailable until the function is deployed, secrets are configured, and the app is built with Supabase settings. The source-code integration alone does not activate a live AI service.
