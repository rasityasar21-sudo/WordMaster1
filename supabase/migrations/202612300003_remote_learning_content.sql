-- Published learning packs are readable by app users.
-- Publishing and editing are deliberately restricted to trusted server-side
-- tooling using the Supabase service role; never ship that key in the app.

create table if not exists public.public_learning_content_packs (
  content_id text not null,
  version integer not null check (version > 0),
  learning_language text not null,
  explanation_language text not null,
  cefr_level text not null check (cefr_level in ('A1', 'A2', 'B1', 'B2', 'C1', 'C2')),
  status text not null default 'draft'
    check (status in ('draft', 'published', 'retired')),
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  published_at timestamptz,
  updated_at timestamptz not null default now(),
  primary key (content_id, version),
  constraint published_pack_requires_timestamp
    check (status <> 'published' or published_at is not null)
);

create index if not exists public_learning_content_packs_lookup_idx
  on public.public_learning_content_packs
  (learning_language, explanation_language, cefr_level, status);

alter table public.public_learning_content_packs enable row level security;

drop policy if exists "Anyone can read published learning packs"
  on public.public_learning_content_packs;
create policy "Anyone can read published learning packs"
  on public.public_learning_content_packs
  for select
  to anon, authenticated
  using (status = 'published');

-- No insert/update/delete policy is intentionally provided.
-- Drafting and publishing must happen through a trusted admin backend.
