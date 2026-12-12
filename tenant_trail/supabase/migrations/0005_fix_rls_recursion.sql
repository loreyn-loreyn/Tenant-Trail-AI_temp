-- SECURITY DEFINER Helper Functions

create or replace function public.user_is_active_tenant_of_unit(target_unit_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.unit_members um
    where um.unit_id = target_unit_id
      and um.tenant_id = auth.uid()
      and um.status = 'active'
  );
$$;

create or replace function public.user_is_landlord_of_unit(target_unit_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.units u
    where u.id = target_unit_id
      and u.landlord_id = auth.uid()
  );
$$;

create or replace function public.user_shares_active_unit_with(target_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.units u
    join public.unit_members um on um.unit_id = u.id and um.status = 'active'
    where (u.landlord_id = auth.uid() and um.tenant_id = target_profile_id)
       or (um.tenant_id = auth.uid() and u.landlord_id = target_profile_id)
  );
$$;

create or replace function public.user_is_landlord()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.role = 'landlord'
  );
$$;

grant execute on function public.user_is_active_tenant_of_unit(uuid) to authenticated;
grant execute on function public.user_is_landlord_of_unit(uuid) to authenticated;
grant execute on function public.user_shares_active_unit_with(uuid) to authenticated;
grant execute on function public.user_is_landlord() to authenticated;

-- Recreate Affected Policies Without Cross-Table RLS Cycles

drop policy if exists "units_select_landlord_or_active_tenant" on public.units;
create policy "units_select_landlord_or_active_tenant"
  on public.units for select
  to authenticated
  using (
    landlord_id = auth.uid()
    or public.user_is_active_tenant_of_unit(id)
  );

drop policy if exists "units_insert_landlord" on public.units;
create policy "units_insert_landlord"
  on public.units for insert
  to authenticated
  with check (
    landlord_id = auth.uid()
    and public.user_is_landlord()
  );

drop policy if exists "unit_members_select_self_or_landlord" on public.unit_members;
create policy "unit_members_select_self_or_landlord"
  on public.unit_members for select
  to authenticated
  using (
    tenant_id = auth.uid()
    or public.user_is_landlord_of_unit(unit_id)
  );

drop policy if exists "unit_members_update_remove" on public.unit_members;
create policy "unit_members_update_remove"
  on public.unit_members for update
  to authenticated
  using (
    tenant_id = auth.uid()
    or public.user_is_landlord_of_unit(unit_id)
  )
  with check (status = 'removed');

drop policy if exists "profiles_select_self_or_unit_counterparty" on public.profiles;
create policy "profiles_select_self_or_unit_counterparty"
  on public.profiles for select
  to authenticated
  using (
    id = auth.uid()
    or public.user_shares_active_unit_with(id)
  );

revoke execute on function public.user_is_active_tenant_of_unit(uuid) from public, anon;
revoke execute on function public.user_is_landlord_of_unit(uuid) from public, anon;
revoke execute on function public.user_shares_active_unit_with(uuid) from public, anon;
revoke execute on function public.user_is_landlord() from public, anon;
