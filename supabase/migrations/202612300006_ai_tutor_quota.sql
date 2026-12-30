-- Server-enforced daily quota for authenticated AI tutor requests.
create table if not exists public.ai_tutor_usage (
  user_id uuid not null references auth.users(id) on delete cascade,
  usage_date date not null default current_date,
  request_count integer not null default 0
    check (request_count >= 0 and request_count <= 30),
  primary key (user_id, usage_date)
);

alter table public.ai_tutor_usage enable row level security;

-- No client policies are intentionally created. Only the Edge Function's
-- service-role client may consume quota through the SECURITY DEFINER RPC.
create or replace function public.consume_ai_tutor_request(
  p_user_id uuid,
  p_daily_limit integer default 30
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_request_count integer;
begin
  if p_user_id is null or p_daily_limit < 1 or p_daily_limit > 30 then
    return false;
  end if;

  insert into public.ai_tutor_usage (user_id, usage_date, request_count)
  values (p_user_id, current_date, 1)
  on conflict (user_id, usage_date)
  do update set request_count = public.ai_tutor_usage.request_count + 1
    where public.ai_tutor_usage.request_count < p_daily_limit
  returning request_count into v_request_count;

  return found;
end;
$$;

revoke all on function public.consume_ai_tutor_request(uuid, integer)
  from public, anon, authenticated;
grant execute on function public.consume_ai_tutor_request(uuid, integer)
  to service_role;
