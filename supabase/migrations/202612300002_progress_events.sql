-- Append-only learning event inbox. Client inserts are restricted to
-- the authenticated user's own rows; clients cannot update or delete events.
create table if not exists public.user_progress_events (
  user_id uuid not null references auth.users(id) on delete cascade,
  event_id text not null,
  device_id text not null,
  event_type text not null,
  occurred_at timestamptz not null,
  payload jsonb not null default '{}'::jsonb,
  schema_version integer not null default 1 check (schema_version > 0),
  received_at timestamptz not null default now(),
  primary key (user_id, event_id)
);

create index if not exists user_progress_events_received_at_idx
  on public.user_progress_events (user_id, received_at, event_id);

alter table public.user_progress_events enable row level security;

drop policy if exists "Users can read their own progress events"
  on public.user_progress_events;
create policy "Users can read their own progress events"
  on public.user_progress_events for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can insert their own progress events"
  on public.user_progress_events;
create policy "Users can insert their own progress events"
  on public.user_progress_events for insert to authenticated
  with check ((select auth.uid()) = user_id);

grant select, insert on public.user_progress_events to authenticated;
