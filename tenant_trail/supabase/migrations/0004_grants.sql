grant usage on schema public to anon, authenticated;

grant select, update                 on public.profiles               to authenticated;
grant select, update                 on public.notification_settings  to authenticated;
grant select, insert, update, delete on public.units                  to authenticated;
grant select, update                 on public.unit_members           to authenticated;
grant select                         on public.invites                to authenticated;
grant select, insert, update, delete on public.issues                 to authenticated;
grant select, insert, update, delete on public.issue_photos           to authenticated;
grant select                         on public.issue_events           to authenticated;
grant select, insert                 on public.issue_notes            to authenticated;
grant select                         on public.schedules              to authenticated;

grant usage, select on sequence public.issue_ticket_seq to authenticated;

do $$
begin
  alter publication supabase_realtime add table public.issue_notes;
exception when duplicate_object then null;
end $$;

revoke references, trigger, truncate on all tables in schema public from anon, authenticated;
