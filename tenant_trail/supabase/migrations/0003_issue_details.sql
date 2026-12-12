do $$
begin
  if to_regclass('public.issues') is null then
    raise exception 'Cannot apply 0002: public.issues is missing. Apply 0001_log_issue_schema.sql first.';
  end if;
  if to_regprocedure('public.user_can_access_unit(uuid)') is null
     or to_regprocedure('public.user_can_read_issue(uuid)') is null then
    raise exception 'Cannot apply 0002: helper functions from 0001 are missing.';
  end if;
  if to_regprocedure('public.set_updated_at()') is null then
    raise exception 'Cannot apply 0002: public.set_updated_at() from 0000 is missing.';
  end if;
end;
$$;

-- Tables

create table if not exists public.issue_events (
  id uuid primary key default gen_random_uuid(),
  issue_id uuid not null references public.issues(id) on delete cascade,
  type text not null check (type in (
    'reported', 'acknowledged', 'responsibility_confirmed', 'scheduled',
    'schedule_confirmed', 'reschedule_requested', 'in_progress', 'resolved', 'declined'
  )),
  actor_id uuid references public.profiles(id) on delete set null,
  message text,
  created_at timestamptz not null default clock_timestamp()
);

create index if not exists issue_events_issue_created_idx
  on public.issue_events (issue_id, created_at asc);

create table if not exists public.issue_notes (
  id uuid primary key default gen_random_uuid(),
  issue_id uuid not null references public.issues(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(trim(body)) > 0),
  created_at timestamptz not null default now()
);

create index if not exists issue_notes_issue_created_idx
  on public.issue_notes (issue_id, created_at asc);

create table if not exists public.schedules (
  id uuid primary key default gen_random_uuid(),
  issue_id uuid not null unique references public.issues(id) on delete cascade,
  proposed_by uuid not null references public.profiles(id) on delete cascade,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status text not null default 'proposed'
    check (status in ('proposed', 'confirmed', 'reschedule_requested')),
  updated_at timestamptz not null default now(),
  constraint schedules_time_range check (ends_at > starts_at)
);

drop trigger if exists schedules_set_updated_at on public.schedules;
create trigger schedules_set_updated_at
  before update on public.schedules
  for each row execute function public.set_updated_at();

-- Helper functions

create or replace function public.user_is_landlord_of_unit(target_unit_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.units u
    where u.id = target_unit_id and u.landlord_id = auth.uid()
  );
$$;

create or replace function public.user_can_write_issue_notes(target_issue_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.issues i
    where i.id = target_issue_id
      and i.is_draft = false
      and public.user_can_access_unit(i.unit_id)
  );
$$;

-- "Reported" event when an issue is published

create or replace function public.log_issue_reported_event()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (tg_op = 'INSERT' and new.is_draft = false)
     or (tg_op = 'UPDATE' and old.is_draft = true and new.is_draft = false) then
    insert into public.issue_events (issue_id, type, actor_id, message)
    values (new.id, 'reported', new.reported_by, 'Issue reported');
  end if;
  return new;
end;
$$;

drop trigger if exists trg_issues_reported_event on public.issues;
create trigger trg_issues_reported_event
  after insert or update on public.issues
  for each row execute function public.log_issue_reported_event();

insert into public.issue_events (issue_id, type, actor_id, message, created_at)
select i.id, 'reported', i.reported_by, 'Issue reported', i.created_at
from public.issues i
where i.is_draft = false
  and not exists (
    select 1 from public.issue_events e
    where e.issue_id = i.id and e.type = 'reported'
  );

-- Row Level Security

alter table public.issue_events enable row level security;
alter table public.issue_notes enable row level security;
alter table public.schedules enable row level security;

drop policy if exists "issue_events_select_policy" on public.issue_events;
create policy "issue_events_select_policy"
  on public.issue_events for select
  to authenticated
  using (public.user_can_read_issue(issue_id));

drop policy if exists "issue_notes_select_policy" on public.issue_notes;
create policy "issue_notes_select_policy"
  on public.issue_notes for select
  to authenticated
  using (public.user_can_read_issue(issue_id));

drop policy if exists "issue_notes_insert_policy" on public.issue_notes;
create policy "issue_notes_insert_policy"
  on public.issue_notes for insert
  to authenticated
  with check (
    author_id = auth.uid()
    and public.user_can_write_issue_notes(issue_id)
  );

drop policy if exists "schedules_select_policy" on public.schedules;
create policy "schedules_select_policy"
  on public.schedules for select
  to authenticated
  using (public.user_can_read_issue(issue_id));

-- Status and schedule functions

create or replace function public.transition_issue_status(
  p_issue_id uuid,
  p_new_status text
)
returns public.issues
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_issue public.issues;
begin
  if v_user_id is null then
    raise exception 'UNAUTHENTICATED: Please sign in first.';
  end if;

  select * into v_issue
  from public.issues
  where id = p_issue_id and is_draft = false
  for update;

  if v_issue.id is null then
    raise exception 'ISSUE_NOT_FOUND: This issue does not exist.';
  end if;

  if not public.user_is_landlord_of_unit(v_issue.unit_id) then
    raise exception 'NOT_LANDLORD: Only the landlord of this unit can change the status.';
  end if;

  if v_issue.status = 'reported' and p_new_status = 'acknowledged' then
    update public.issues set status = 'acknowledged'
    where id = v_issue.id returning * into v_issue;

    insert into public.issue_events (issue_id, type, actor_id, message)
    values (v_issue.id, 'acknowledged', v_user_id, 'Acknowledged by landlord');
    insert into public.issue_events (issue_id, type, actor_id, message)
    values (v_issue.id, 'responsibility_confirmed', v_user_id, 'Responsibility confirmed: landlord');

  elsif v_issue.status = 'reported' and p_new_status = 'declined' then
    update public.issues set status = 'declined'
    where id = v_issue.id returning * into v_issue;

    insert into public.issue_events (issue_id, type, actor_id, message)
    values (v_issue.id, 'declined', v_user_id, 'Declined by landlord');

  elsif v_issue.status = 'in_progress' and p_new_status = 'resolved' then
    update public.issues set status = 'resolved'
    where id = v_issue.id returning * into v_issue;

    insert into public.issue_events (issue_id, type, actor_id, message)
    values (v_issue.id, 'resolved', v_user_id, 'Marked as resolved');

  else
    raise exception 'INVALID_TRANSITION: Cannot move an issue from % to %.',
      v_issue.status, p_new_status;
  end if;

  return v_issue;
end;
$$;

create or replace function public.propose_schedule(
  p_issue_id uuid,
  p_starts_at timestamptz,
  p_ends_at timestamptz
)
returns public.schedules
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_issue public.issues;
  v_schedule public.schedules;
begin
  if v_user_id is null then
    raise exception 'UNAUTHENTICATED: Please sign in first.';
  end if;

  select * into v_issue
  from public.issues
  where id = p_issue_id and is_draft = false
  for update;

  if v_issue.id is null then
    raise exception 'ISSUE_NOT_FOUND: This issue does not exist.';
  end if;

  if not public.user_is_landlord_of_unit(v_issue.unit_id) then
    raise exception 'NOT_LANDLORD: Only the landlord of this unit can propose a time.';
  end if;

  if v_issue.status not in ('acknowledged', 'scheduled') then
    raise exception 'INVALID_TRANSITION: A time can only be proposed after the issue is acknowledged (current status: %).',
      v_issue.status;
  end if;

  if p_ends_at <= p_starts_at then
    raise exception 'INVALID_TIME_RANGE: The end time must be after the start time.';
  end if;

  insert into public.schedules (issue_id, proposed_by, starts_at, ends_at, status)
  values (p_issue_id, v_user_id, p_starts_at, p_ends_at, 'proposed')
  on conflict (issue_id) do update
    set proposed_by = excluded.proposed_by,
        starts_at = excluded.starts_at,
        ends_at = excluded.ends_at,
        status = 'proposed'
  returning * into v_schedule;

  update public.issues set status = 'scheduled' where id = p_issue_id;

  insert into public.issue_events (issue_id, type, actor_id, message)
  values (p_issue_id, 'scheduled', v_user_id, 'Time proposed by landlord');

  return v_schedule;
end;
$$;

create or replace function public.confirm_schedule(
  p_issue_id uuid
)
returns public.schedules
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_issue public.issues;
  v_schedule public.schedules;
begin
  if v_user_id is null then
    raise exception 'UNAUTHENTICATED: Please sign in first.';
  end if;

  select * into v_issue
  from public.issues
  where id = p_issue_id and is_draft = false
  for update;

  if v_issue.id is null or not public.user_can_access_unit(v_issue.unit_id) then
    raise exception 'ISSUE_NOT_FOUND: This issue does not exist.';
  end if;

  select * into v_schedule
  from public.schedules
  where issue_id = p_issue_id
  for update;

  if v_schedule.id is null
     or v_schedule.status <> 'proposed'
     or v_issue.status <> 'scheduled' then
    raise exception 'NOTHING_TO_CONFIRM: There is no proposed time to confirm.';
  end if;

  if v_schedule.proposed_by = v_user_id then
    raise exception 'SAME_PARTY: The other person must confirm the proposed time.';
  end if;

  update public.schedules set status = 'confirmed'
  where id = v_schedule.id returning * into v_schedule;

  update public.issues set status = 'in_progress' where id = p_issue_id;

  insert into public.issue_events (issue_id, type, actor_id, message)
  values (p_issue_id, 'schedule_confirmed', v_user_id, 'Schedule confirmed');
  insert into public.issue_events (issue_id, type, actor_id, message)
  values (p_issue_id, 'in_progress', v_user_id, 'Work in progress');

  return v_schedule;
end;
$$;

create or replace function public.request_reschedule(
  p_issue_id uuid,
  p_message text default null
)
returns public.schedules
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_issue public.issues;
  v_schedule public.schedules;
begin
  if v_user_id is null then
    raise exception 'UNAUTHENTICATED: Please sign in first.';
  end if;

  select * into v_issue
  from public.issues
  where id = p_issue_id and is_draft = false
  for update;

  if v_issue.id is null or not public.user_can_access_unit(v_issue.unit_id) then
    raise exception 'ISSUE_NOT_FOUND: This issue does not exist.';
  end if;

  select * into v_schedule
  from public.schedules
  where issue_id = p_issue_id
  for update;

  if v_schedule.id is null
     or v_schedule.status <> 'proposed'
     or v_issue.status <> 'scheduled' then
    raise exception 'NOTHING_TO_RESCHEDULE: There is no proposed time to change.';
  end if;

  if v_schedule.proposed_by = v_user_id then
    raise exception 'SAME_PARTY: The other person must request a different time.';
  end if;

  update public.schedules set status = 'reschedule_requested'
  where id = v_schedule.id returning * into v_schedule;

  insert into public.issue_events (issue_id, type, actor_id, message)
  values (
    p_issue_id,
    'reschedule_requested',
    v_user_id,
    coalesce(nullif(trim(p_message), ''), 'Reschedule requested')
  );

  return v_schedule;
end;
$$;

grant execute on function public.transition_issue_status(uuid, text) to authenticated;
grant execute on function public.propose_schedule(uuid, timestamptz, timestamptz) to authenticated;
grant execute on function public.confirm_schedule(uuid) to authenticated;
grant execute on function public.request_reschedule(uuid, text) to authenticated;

-- Realtime (notes appear live for the other person)

do $$
declare
  t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['issue_notes', 'issue_events', 'schedules'] loop
      begin
        execute format('alter publication supabase_realtime add table public.%I', t);
      exception when duplicate_object then
        null;
      end;
    end loop;
  end if;
end;
$$;
