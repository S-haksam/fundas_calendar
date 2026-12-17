-- Run this once in the Supabase SQL Editor.
-- Then create/confirm the Auth user maxillianonlineshoeshop@gmail.com in
-- Authentication > Users, and set a strong unique password for that account.
-- The calendar payload is intentionally readable by anyone with the page link;
-- only that exact Auth email can save changes through the function below.
-- Never put a Supabase secret/service-role key in the browser app.
create table if not exists public.fundas_calendar (
  id integer primary key check (id = 1),
  payload jsonb not null default '{}'::jsonb check (jsonb_typeof(payload) = 'object'),
  updated_at timestamptz not null default now()
);

insert into public.fundas_calendar (id, payload)
values (1, '{}'::jsonb)
on conflict (id) do nothing;

alter table public.fundas_calendar enable row level security;

drop policy if exists "Calendar is publicly readable" on public.fundas_calendar;
create policy "Calendar is publicly readable"
  on public.fundas_calendar for select
  using (true);

revoke all on public.fundas_calendar from anon, authenticated;
grant select on public.fundas_calendar to anon, authenticated;

create or replace function public.save_fundas_calendar(
  p_payload jsonb,
  p_expected_updated_at timestamptz
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  saved_at timestamptz;
begin
  if lower(coalesce(auth.jwt() ->> 'email', '')) <> 'maxillianonlineshoeshop@gmail.com' then
    raise exception 'Not authorized to edit the Fundas calendar' using errcode = '42501';
  end if;

  if jsonb_typeof(p_payload) <> 'object' then
    raise exception 'Calendar payload must be a JSON object' using errcode = '22023';
  end if;

  update public.fundas_calendar
  set payload = p_payload, updated_at = now()
  where id = 1 and updated_at = p_expected_updated_at
  returning updated_at into saved_at;

  if saved_at is null then
    raise exception 'Calendar changed since it was loaded; reload before saving' using errcode = '40001';
  end if;

  return jsonb_build_object('updated_at', saved_at);
end;
$$;

revoke all on function public.save_fundas_calendar(jsonb, timestamptz) from public, anon;
grant execute on function public.save_fundas_calendar(jsonb, timestamptz) to authenticated;
