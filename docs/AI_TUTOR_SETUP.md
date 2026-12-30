# WordMaster AI tutor setup

The mobile AI tutor calls the protected `word-coach` Supabase Edge Function. The OpenAI credential is read only by the server function and must never be added to Flutter source, app assets, or a committed environment file.

## Required one-time account setup

You need:
- A Supabase project for WordMaster and its project reference.
- An OpenAI API key with API billing/usage enabled.
- Supabase CLI installed and authenticated with `supabase login`.

The repository cannot create or access these private accounts on your behalf. Do not paste API keys into GitHub, Flutter code, or this chat.

## Deploy the backend

From the repository root, in a trusted local terminal:

```sh
export SUPABASE_PROJECT_REF="your-project-ref"
export OPENAI_API_KEY="your-server-side-openai-key"
# Optional:
export OPENAI_MODEL="gpt-4.1-mini"

./scripts/deploy_word_coach.sh
```

The script links the selected project, applies the checked-in migrations (including the daily AI quota migration), writes the OpenAI key to a temporary permission-restricted environment file, uploads it as a Supabase server secret, removes the temporary file, and deploys `word-coach`. It stops if the project reference or OpenAI key is missing. Supabase CLI authentication is still required.

## Build the mobile app

Use the URL and publishable key from the same Supabase project:

```sh
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

The app initializes Supabase only when both build-time values are present. Open **Hesap ve bulut** to create an account or sign in, then open **AI İngilizce koçu**. A verified signed-in session is required to make requests.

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
- Success response: `{"answer":"...","model":"..." }`.

## Security and operations

- `supabase/config.toml` keeps JWT verification enabled for the function.
- The function independently verifies the Supabase user JWT.
- The OpenAI API key is stored as an Edge Function secret and never sent to the mobile client.
- Input length and supported modes/levels are validated server-side.
- Responses are capped at 550 tokens.
- A database-backed server quota limits each authenticated user to 30 requests per day.
- The service-role key is used only inside the Edge Function and must never be embedded in the app.
- Configure provider spending limits and operational monitoring before public release.

## Troubleshooting

- **AI setup screen appears:** the app was built without valid `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` values.
- **Sign-in required:** open the account section, create an account or sign in, then retry.
- **AI server not configured:** check that the deploy script completed and that `OPENAI_API_KEY` exists in the Supabase project's function secrets.
- **Quota migration error:** run `supabase db push --linked` for the linked project and check migration output.
- **Provider error:** check OpenAI API access, billing, model availability and Supabase function logs.

A source-code integration is not a live AI service until the private Supabase project is configured, the migrations and function are deployed, and the app is built with that project's public client configuration.
