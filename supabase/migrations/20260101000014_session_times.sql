-- ============================================================
--  MEDS — A session can never end before it starts  (issue #14)
--  start_time is the server's clock, but the app sends end_time from the
--  phone's clock, so a phone running behind stored an end before the start.
--  Run after supabase_setup_sessions.sql. Safe to re-run.
-- ============================================================

create or replace function public.fix_session_end_time()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  -- Only when end_time is being written, so unrelated edits change nothing.
  if new.end_time < new.start_time
     and (tg_op = 'INSERT' or new.end_time is distinct from old.end_time) then
    new.end_time := greatest(now(), new.start_time);
  end if;
  return new;
end;
$$;

drop trigger if exists sessions_fix_end_time on public.detection_sessions;
create trigger sessions_fix_end_time
  before insert or update on public.detection_sessions
  for each row execute function public.fix_session_end_time();

-- Repair rows already stored: end at the last reading, or at the start.
update public.detection_sessions s
set end_time = greatest(s.start_time, coalesce(
  (select max(r.created_at) from public.emotion_readings r where r.session_id = s.session_id),
  s.start_time))
where s.end_time < s.start_time;
