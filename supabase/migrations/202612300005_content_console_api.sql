-- Authenticated, role-gated RPC surface for the WordMaster editorial console.
-- No service-role key is ever required by the browser client.

create or replace function public.create_learning_content_pack_draft(
  p_content_id text,
  p_version integer,
  p_learning_language text,
  p_explanation_language text,
  p_cefr_level text,
  p_payload jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required.';
  end if;
  if not public.wordmaster_has_content_role(array['content_editor', 'content_admin']) then
    raise exception 'Content editor permission required.';
  end if;
  if nullif(trim(p_content_id), '') is null
     or nullif(trim(p_learning_language), '') is null
     or nullif(trim(p_explanation_language), '') is null then
    raise exception 'Content ID and language codes are required.';
  end if;
  if p_version is null or p_version < 1 then
    raise exception 'Version must be a positive integer.';
  end if;
  if p_cefr_level not in ('A1', 'A2', 'B1', 'B2', 'C1', 'C2') then
    raise exception 'Unsupported CEFR level.';
  end if;
  if p_payload is null or jsonb_typeof(p_payload) <> 'object' then
    raise exception 'Payload must be a JSON object.';
  end if;
  if p_payload->>'contentId' is distinct from p_content_id then
    raise exception 'Payload contentId must match the record.';
  end if;
  if exists (
    select 1 from public.public_learning_content_packs
    where content_id = p_content_id and version >= p_version
  ) then
    raise exception 'Version must be greater than every existing version.';
  end if;

  insert into public.public_learning_content_packs (
    content_id, version, learning_language, explanation_language,
    cefr_level, status, payload, published_at, updated_at
  ) values (
    p_content_id, p_version, p_learning_language, p_explanation_language,
    p_cefr_level, 'draft', p_payload, null, now()
  );
end;
$$;

create or replace function public.list_learning_content_drafts()
returns table (
  content_id text,
  version integer,
  learning_language text,
  explanation_language text,
  cefr_level text,
  updated_at timestamptz,
  latest_decision text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required.';
  end if;
  if not public.wordmaster_has_content_role(
    array['content_editor', 'content_reviewer', 'content_admin']
  ) then
    raise exception 'Content console permission required.';
  end if;

  return query
  select p.content_id, p.version, p.learning_language,
         p.explanation_language, p.cefr_level, p.updated_at,
         (
           select r.decision
           from public.learning_content_pack_reviews r
           where r.content_id = p.content_id and r.version = p.version
           order by r.reviewed_at desc, r.id desc
           limit 1
         )
  from public.public_learning_content_packs p
  where p.status = 'draft'
  order by p.updated_at desc, p.content_id, p.version desc;
end;
$$;

create or replace function public.get_learning_content_draft(
  p_content_id text,
  p_version integer
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_payload jsonb;
begin
  if auth.uid() is null then
    raise exception 'Authentication required.';
  end if;
  if not public.wordmaster_has_content_role(
    array['content_editor', 'content_reviewer', 'content_admin']
  ) then
    raise exception 'Content console permission required.';
  end if;

  select p.payload into v_payload
  from public.public_learning_content_packs p
  where p.content_id = p_content_id
    and p.version = p_version
    and p.status = 'draft';

  if not found then
    raise exception 'Draft not found.';
  end if;
  return v_payload;
end;
$$;

create or replace function public.get_learning_content_review_history(
  p_content_id text,
  p_version integer
)
returns table (
  decision text,
  notes text,
  reviewer_id uuid,
  reviewed_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required.';
  end if;
  if not public.wordmaster_has_content_role(
    array['content_editor', 'content_reviewer', 'content_admin']
  ) then
    raise exception 'Content console permission required.';
  end if;

  return query
  select r.decision, r.notes, r.reviewer_id, r.reviewed_at
  from public.learning_content_pack_reviews r
  where r.content_id = p_content_id and r.version = p_version
  order by r.reviewed_at desc, r.id desc;
end;
$$;

revoke all on function public.create_learning_content_pack_draft(text, integer, text, text, text, jsonb) from public, anon;
revoke all on function public.list_learning_content_drafts() from public, anon;
revoke all on function public.get_learning_content_draft(text, integer) from public, anon;
revoke all on function public.get_learning_content_review_history(text, integer) from public, anon;

grant execute on function public.create_learning_content_pack_draft(text, integer, text, text, text, jsonb) to authenticated;
grant execute on function public.list_learning_content_drafts() to authenticated;
grant execute on function public.get_learning_content_draft(text, integer) to authenticated;
grant execute on function public.get_learning_content_review_history(text, integer) to authenticated;
