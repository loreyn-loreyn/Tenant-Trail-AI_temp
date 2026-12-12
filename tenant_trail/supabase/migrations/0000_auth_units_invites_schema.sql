create extension if not exists pgcrypto;

-- Tables

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text check (role in ('landlord', 'tenant')),
  full_name text not null default '',
  email text not null default '',
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.notification_settings (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  push boolean not null default true,
  email boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.units (
  id uuid primary key default gen_random_uuid(),
  landlord_id uuid not null references public.profiles(id) on delete cascade,
  address text not null,
  unit_number text not null,
  nickname text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists units_landlord_id_idx
  on public.units (landlord_id);

create table if not exists public.unit_members (
  id uuid primary key default gen_random_uuid(),
  unit_id uuid not null references public.units(id) on delete cascade,
  tenant_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'active' check (status in ('active', 'removed')),
  joined_at timestamptz not null default now(),
  removed_at timestamptz
);

create unique index if not exists unit_members_one_active_tenant_per_unit
  on public.unit_members (unit_id)
  where status = 'active';

create index if not exists unit_members_tenant_status_idx
  on public.unit_members (tenant_id, status);

create table if not exists public.invites (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[0-9]{6}$'),
  unit_id uuid not null references public.units(id) on delete cascade,
  tenant_email text not null,
  expires_at timestamptz not null default (now() + interval '7 days'),
  used_at timestamptz,
  used_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists invites_unit_id_idx
  on public.invites (unit_id);

-- Triggers

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists notification_settings_set_updated_at on public.notification_settings;
create trigger notification_settings_set_updated_at
  before update on public.notification_settings
  for each row execute function public.set_updated_at();

drop trigger if exists units_set_updated_at on public.units;
create trigger units_set_updated_at
  before update on public.units
  for each row execute function public.set_updated_at();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, email)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data->>'full_name'), ''), ''),
    coalesce(new.email, '')
  )
  on conflict (id) do nothing;

  insert into public.notification_settings (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.prevent_profile_role_change()
returns trigger
language plpgsql
as $$
begin
  if old.role is not null and new.role is distinct from old.role then
    raise exception 'ROLE_LOCKED: User role cannot be changed once set.';
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_prevent_role_change on public.profiles;
create trigger profiles_prevent_role_change
  before update on public.profiles
  for each row execute function public.prevent_profile_role_change();

-- Row Level Security (RLS)

alter table public.profiles enable row level security;
alter table public.notification_settings enable row level security;
alter table public.units enable row level security;
alter table public.unit_members enable row level security;
alter table public.invites enable row level security;

drop policy if exists "profiles_select_self_or_unit_counterparty" on public.profiles;
create policy "profiles_select_self_or_unit_counterparty"
  on public.profiles for select
  to authenticated
  using (
    id = auth.uid()
    or exists (
      select 1
      from public.units u
      join public.unit_members um on um.unit_id = u.id and um.status = 'active'
      where (u.landlord_id = auth.uid() and um.tenant_id = profiles.id)
         or (um.tenant_id = auth.uid() and u.landlord_id = profiles.id)
    )
  );

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update
  to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

drop policy if exists "notification_settings_select_own" on public.notification_settings;
create policy "notification_settings_select_own"
  on public.notification_settings for select
  to authenticated
  using (user_id = auth.uid());

drop policy if exists "notification_settings_update_own" on public.notification_settings;
create policy "notification_settings_update_own"
  on public.notification_settings for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "units_select_landlord_or_active_tenant" on public.units;
create policy "units_select_landlord_or_active_tenant"
  on public.units for select
  to authenticated
  using (
    landlord_id = auth.uid()
    or exists (
      select 1 from public.unit_members um
      where um.unit_id = units.id
        and um.tenant_id = auth.uid()
        and um.status = 'active'
    )
  );

drop policy if exists "units_insert_landlord" on public.units;
create policy "units_insert_landlord"
  on public.units for insert
  to authenticated
  with check (
    landlord_id = auth.uid()
    and exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'landlord'
    )
  );

drop policy if exists "units_update_landlord" on public.units;
create policy "units_update_landlord"
  on public.units for update
  to authenticated
  using (landlord_id = auth.uid())
  with check (landlord_id = auth.uid());

drop policy if exists "units_delete_landlord" on public.units;
create policy "units_delete_landlord"
  on public.units for delete
  to authenticated
  using (landlord_id = auth.uid());

drop policy if exists "unit_members_select_self_or_landlord" on public.unit_members;
create policy "unit_members_select_self_or_landlord"
  on public.unit_members for select
  to authenticated
  using (
    tenant_id = auth.uid()
    or exists (
      select 1 from public.units u
      where u.id = unit_members.unit_id and u.landlord_id = auth.uid()
    )
  );

drop policy if exists "unit_members_update_remove" on public.unit_members;
create policy "unit_members_update_remove"
  on public.unit_members for update
  to authenticated
  using (
    tenant_id = auth.uid()
    or exists (
      select 1 from public.units u
      where u.id = unit_members.unit_id and u.landlord_id = auth.uid()
    )
  )
  with check (status = 'removed');

drop policy if exists "invites_select_landlord" on public.invites;
create policy "invites_select_landlord"
  on public.invites for select
  to authenticated
  using (
    exists (
      select 1 from public.units u
      where u.id = invites.unit_id and u.landlord_id = auth.uid()
    )
  );

-- Invite RPC Functions

create or replace function public.generate_invite_code()
returns text
language plpgsql
as $$
declare
  candidate text;
  attempts integer := 0;
begin
  loop
    attempts := attempts + 1;
    candidate := lpad((floor(random() * 1000000))::int::text, 6, '0');
    if not exists (select 1 from public.invites where code = candidate) then
      return candidate;
    end if;
    if attempts > 50 then
      raise exception 'Could not generate a unique invite code.';
    end if;
  end loop;
end;
$$;

create or replace function public.create_invite(
  p_unit_id uuid,
  p_tenant_email text
)
returns public.invites
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_role text;
  v_email text := lower(trim(coalesce(p_tenant_email, '')));
  v_invite public.invites;
begin
  if v_user_id is null then
    raise exception 'UNAUTHENTICATED: Please sign in first.';
  end if;

  select role into v_role from public.profiles where id = v_user_id;
  if v_role is distinct from 'landlord' then
    raise exception 'ROLE_NOT_LANDLORD: Only landlords can create invites.';
  end if;

  if not exists (
    select 1 from public.units
    where id = p_unit_id and landlord_id = v_user_id
  ) then
    raise exception 'UNIT_NOT_FOUND: Unit does not exist or does not belong to you.';
  end if;

  if v_email = '' then
    raise exception 'INVALID_EMAIL: Tenant email is required.';
  end if;

  insert into public.invites (code, unit_id, tenant_email, expires_at)
  values (
    public.generate_invite_code(),
    p_unit_id,
    v_email,
    now() + interval '7 days'
  )
  returning * into v_invite;

  return v_invite;
end;
$$;

create or replace function public.resend_invite(
  p_invite_id uuid
)
returns public.invites
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_invite public.invites;
begin
  if v_user_id is null then
    raise exception 'UNAUTHENTICATED: Please sign in first.';
  end if;

  select i.* into v_invite
  from public.invites i
  join public.units u on u.id = i.unit_id
  where i.id = p_invite_id and u.landlord_id = v_user_id;

  if v_invite.id is null then
    raise exception 'INVITE_NOT_FOUND: Invite does not exist or does not belong to you.';
  end if;

  if v_invite.used_at is not null then
    raise exception 'CODE_ALREADY_USED: This invite has already been redeemed.';
  end if;

  update public.invites
  set code = public.generate_invite_code(),
      expires_at = now() + interval '7 days'
  where id = p_invite_id
  returning * into v_invite;

  return v_invite;
end;
$$;

create or replace function public.redeem_invite(
  p_code text
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_profile public.profiles;
  v_invite public.invites;
  v_clean_code text := trim(coalesce(p_code, ''));
begin
  if v_user_id is null then
    raise exception 'UNAUTHENTICATED: Please sign in first.';
  end if;

  select * into v_profile from public.profiles where id = v_user_id;
  if v_profile.id is null or v_profile.role is distinct from 'tenant' then
    raise exception 'ROLE_NOT_TENANT: Only tenant accounts can redeem an invite code.';
  end if;

  select * into v_invite
  from public.invites
  where code = v_clean_code
  for update;

  if v_invite.id is null then
    raise exception 'INVALID_CODE: Invalid invitation code. Please check with your landlord.';
  end if;

  if v_invite.used_at is not null then
    raise exception 'CODE_ALREADY_USED: This invitation code has already been used.';
  end if;

  if v_invite.expires_at < now() then
    raise exception 'CODE_EXPIRED: This invitation code has expired. Ask your landlord to resend it.';
  end if;

  if lower(trim(v_invite.tenant_email)) <> lower(trim(v_profile.email)) then
    raise exception 'EMAIL_MISMATCH: This invitation code was sent to a different email address.';
  end if;

  if exists (
    select 1 from public.unit_members
    where unit_id = v_invite.unit_id and status = 'active'
  ) then
    raise exception 'UNIT_OCCUPIED: This unit already has an active tenant.';
  end if;

  update public.invites
  set used_at = now(),
      used_by = v_user_id
  where id = v_invite.id;

  insert into public.unit_members (unit_id, tenant_id, status)
  values (v_invite.unit_id, v_user_id, 'active');

  return v_invite.unit_id;
end;
$$;

revoke all on function public.generate_invite_code() from public;
grant execute on function public.create_invite(uuid, text) to authenticated;
grant execute on function public.resend_invite(uuid) to authenticated;
grant execute on function public.redeem_invite(text) to authenticated;
