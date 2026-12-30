#!/usr/bin/env bash
set -euo pipefail

: "${SUPABASE_PROJECT_REF:?Set SUPABASE_PROJECT_REF to the WordMaster Supabase project ref}"
: "${OPENAI_API_KEY:?Set OPENAI_API_KEY in this shell before deployment}"

if ! command -v supabase >/dev/null 2>&1; then
  echo "Supabase CLI is required. Install it from the official Supabase CLI documentation." >&2
  exit 1
fi

echo "Linking Supabase project..."
supabase link --project-ref "$SUPABASE_PROJECT_REF"

echo "Applying checked-in database migrations..."
supabase db push --linked

echo "Configuring server-only AI secrets..."
secret_file="$(mktemp)"
chmod 600 "$secret_file"
trap 'rm -f "$secret_file"' EXIT
printf 'OPENAI_API_KEY=%s\nOPENAI_MODEL=%s\n' \
  "$OPENAI_API_KEY" "${OPENAI_MODEL:-gpt-4.1-mini}" > "$secret_file"
supabase secrets set --env-file "$secret_file" --project-ref "$SUPABASE_PROJECT_REF"

echo "Deploying the protected WordMaster AI function..."
supabase functions deploy word-coach --project-ref "$SUPABASE_PROJECT_REF"

echo
echo "AI Edge Function deployment finished."
echo "Next: build the Flutter app with SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY."
echo "Never put OPENAI_API_KEY or a service-role key in the mobile build."
