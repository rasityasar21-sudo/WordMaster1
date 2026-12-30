-- WordMaster initial private user-data schema.
-- Apply through the Supabase SQL Editor or Supabase CLI migrations.
-- Every user-owned table enforces ownership with Row Level Security.

create table if not exists public.user_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.user_progress_snapshots (
  user_id uuid primary key references auth.users(id) on delete cascade,
  snapshot jsonb not null default '{}'::jsonb,
  schema_version integer not null default 1 check (schema_version > 0),
  updated_at timestamptz not null default now()
);

create table if not exists public.user_learning_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  settings jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.user_profiles enable row level security;
alter table public.user_progress_snapshots enable row level security;
alter table public.user_learning_settings enable row level security;

drop policy if exists "Users can read their own profile" on public.user_profiles;
create policy "Users can read their own profile"
  on public.user_profiles for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can update their own profile" on public.user_profiles;
create policy "Users can update their own profile"
  on public.user_profiles for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can read their own progress" on public.user_progress_snapshots;
create policy "Users can read their own progress"
  on public.user_progress_snapshots for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can insert their own progress" on public.user_progress_snapshots;
create policy "Users can insert their own progress"
  on public.user_progress_snapshots for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can update their own progress" on public.user_progress_snapshots;
create policy "Users can update their own progress"
  on public.user_progress_snapshots for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can read their own learning settings" on public.user_learning_settings;
create policy "Users can read their own learning settings"
  on public.user_learning_settings for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can insert their own learning settings" on public.user_learning_settings;
create policy "Users can insert their own learning settings"
  on public.user_learning_settings for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can update their own learning settings" on public.user_learning_settings;
create policy "Users can update their own learning settings"
  on public.user_learning_settings for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

grant select, update on public.user_profiles to authenticated;
grant select, insert, update on public.user_progress_snapshots to authenticated;
grant select, insert, update on public.user_learning_settings to authenticated;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.user_profiles (user_id)
  values (new.id)
  on conflict (user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();
