-- Controlled editorial workflow for learning content.
-- Assign roles only from a trusted server using the service-role key.
-- Never expose the service-role key in the mobile or web client.

create table if not exists public.wordmaster_user_roles (
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('content_editor', 'content_reviewer', 'content_admin')),
  assigned_at timestamptz not null default now(),
  primary key (user_id, role)
);

alter table public.wordmaster_user_roles enable row level security;
revoke all on public.wordmaster_user_roles from anon, authenticated;
grant select on public.public_learning_content_packs to anon, authenticated;

create table if not exists public.learning_content_pack_reviews (
  id bigint generated always as identity primary key,
  content_id text not null,
  version integer not null check (version > 0),
  reviewer_id uuid not null references auth.users(id),
  decision text not null check (decision in ('approved', 'rejected')),
  notes text,
  reviewed_at timestamptz not null default now(),
  foreign key (content_id, version)
    references public.public_learning_content_packs(content_id, version)
    on delete cascade
);

create index if not exists learning_content_pack_reviews_latest_idx
  on public.learning_content_pack_reviews(content_id, version, reviewed_at desc);

alter table public.learning_content_pack_reviews enable row level security;
revoke all on public.learning_content_pack_reviews from anon, authenticated;

create or replace function public.wordmaster_has_content_role(p_roles text[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.wordmaster_user_roles r
    where r.user_id = (select auth.uid())
      and r.role = any(p_roles)
  );
$$;

revoke all on function public.wordmaster_has_content_role(text[]) from public, anon, authenticated;

create or replace function public.review_learning_content_pack(
  p_content_id text,
  p_version integer,
  p_decision text,
  p_notes text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pack public.public_learning_content_packs%rowtype;
begin
  if auth.uid() is null then
    raise exception 'Authentication required.';
  end if;
  if not public.wordmaster_has_content_role(array['content_reviewer', 'content_admin']) then
    raise exception 'Content reviewer permission required.';
  end if;
  if p_decision not in ('approved', 'rejected') then
    raise exception 'Decision must be approved or rejected.';
  end if;

  select * into v_pack
  from public.public_learning_content_packs
  where content_id = p_content_id and version = p_version
  for update;

  if not found or v_pack.status <> 'draft' then
    raise exception 'Only an existing draft version can be reviewed.';
  end if;

  insert into public.learning_content_pack_reviews
    (content_id, version, reviewer_id, decision, notes)
  values
    (p_content_id, p_version, auth.uid(), p_decision, nullif(trim(p_notes), ''));

  update public.public_learning_content_packs
  set payload = jsonb_set(
        jsonb_set(payload, '{status}', to_jsonb(case when p_decision = 'approved' then 'approved' else 'draft' end)),
        '{reviewRequiredBeforePublication}', to_jsonb(p_decision <> 'approved')
      ),
      updated_at = now()
  where content_id = p_content_id and version = p_version;
end;
$$;

create or replace function public.publish_learning_content_pack(
  p_content_id text,
  p_version integer
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pack public.public_learning_content_packs%rowtype;
  v_words jsonb;
  v_word_count integer;
  v_unique_ids integer;
  v_unique_words integer;
begin
  if auth.uid() is null then
    raise exception 'Authentication required.';
  end if;
  if not public.wordmaster_has_content_role(array['content_editor', 'content_admin']) then
    raise exception 'Content editor permission required.';
  end if;

  select * into v_pack
  from public.public_learning_content_packs
  where content_id = p_content_id and version = p_version
  for update;

  if not found or v_pack.status <> 'draft' then
    raise exception 'Only an existing draft version can be published.';
  end if;

  if not exists (
    select 1
    from (
      select r.decision
      from public.learning_content_pack_reviews r
      where r.content_id = p_content_id
        and r.version = p_version
      order by r.reviewed_at desc, r.id desc
      limit 1
    ) latest_review
    where latest_review.decision = 'approved'
  ) then
    raise exception 'The latest review for this version must be approved.';
  end if;

  if v_pack.payload->>'contentId' is distinct from p_content_id
     or v_pack.payload->>'status' is distinct from 'approved'
     or v_pack.payload->>'reviewRequiredBeforePublication' is distinct from 'false' then
    raise exception 'Content payload metadata is incomplete or unapproved.';
  end if;

  v_words := v_pack.payload->'words';
  if jsonb_typeof(v_words) is distinct from 'array' then
    raise exception 'Content pack words must be an array.';
  end if;
  if jsonb_array_length(v_words) = 0 then
    raise exception 'A content pack must contain at least one word.';
  end if;

  select count(*),
         count(distinct lower(trim(item->>'id'))),
         count(distinct lower(trim(item->>'word')))
    into v_word_count, v_unique_ids, v_unique_words
  from jsonb_array_elements(v_words) item;

  if v_word_count <> v_unique_ids or v_word_count <> v_unique_words then
    raise exception 'Word IDs and vocabulary entries must be unique.';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(v_words) item
    where nullif(trim(item->>'id'), '') is null
       or nullif(trim(item->>'word'), '') is null
       or nullif(trim(item->>'meaning'), '') is null
       or nullif(trim(item->>'example'), '') is null
       or nullif(trim(item->>'translation'), '') is null
       or nullif(trim(item->>'partOfSpeech'), '') is null
  ) then
    raise exception 'Every word must have an ID, text, meaning, example, translation and part of speech.';
  end if;

  update public.public_learning_content_packs
  set status = 'retired',
      updated_at = now()
  where content_id = p_content_id
    and version <> p_version
    and status = 'published';

  update public.public_learning_content_packs
  set status = 'published',
      published_at = now(),
      updated_at = now()
  where content_id = p_content_id and version = p_version;
end;
$$;

revoke all on function public.review_learning_content_pack(text, integer, text, text) from public, anon;
revoke all on function public.publish_learning_content_pack(text, integer) from public, anon;
grant execute on function public.review_learning_content_pack(text, integer, text, text) to authenticated;
grant execute on function public.publish_learning_content_pack(text, integer) to authenticated;
