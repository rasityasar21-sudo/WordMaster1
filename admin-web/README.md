# WordMaster Content Console

A separate browser-based editorial console built with Vite, React, TypeScript and Supabase Auth/RPC.

## Local setup

1. Install Node.js 22 or newer.
2. Copy `.env.example` to `.env`.
3. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` to the project's public URL and anon/publishable key.
4. Apply Supabase migrations `001` through `005` in order.
5. Assign editor/reviewer/admin roles using a trusted server-side process. Do not expose the service-role key.
6. Run:

```sh
npm install
npm run dev
```

Production build: `npm run build`.

## Security boundary

The browser only uses the public anon/publishable key. Authorization is enforced by database roles and SECURITY DEFINER RPC functions. Never add the service-role key to `.env`, a `VITE_*` variable, the source tree, or a mobile app.

## Current scope and known limitations

- Email/password sign-in.
- Role-gated draft listing, draft creation, draft retrieval, review history, approve/reject and publish actions.
- The SQL publication function independently validates payload quality and latest review decision.
- Draft versions are immutable. The current UI creates version 1 for a new content ID; creating a later version for an existing ID is a follow-up feature.
- Add individual vocabulary entries or import a JSON array with required-field and duplicate checks.
- Save edits as a new immutable content version; the prior version is preserved.
- The browser-side checks improve editor feedback; the database publication function remains the final quality/security gate.
- Password reset, invitation flow, audit export and deployment configuration are not included yet.

This is a development scaffold, not a deployed production admin service. Configure Supabase and validate migrations before using real editorial accounts.
