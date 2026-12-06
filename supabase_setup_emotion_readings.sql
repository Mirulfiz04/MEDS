-- ============================================================
--  MEDS — emotion_readings base table  (run right AFTER supabase_setup.sql)
--  The live project created this table by hand before the setup files
--  existed, so a fresh project could not be rebuilt from the repo.
--  Columns copied from the old schema dump; session_id and user_id are
--  added later by supabase_setup_sessions.sql / _user_analytics.sql.
--  On the live project this is a no-op (IF NOT EXISTS).
-- ============================================================

create table if not exists public.emotion_readings (
  id             bigserial primary key,
  created_at     timestamptz default now(),
  emotion        text not null,
  confidence     real not null,             -- 0–100 (percent)
  hr             integer default 0,
  spo2           integer default 0,
  sensor_quality text default 'WAITING'
);

alter table public.emotion_readings enable row level security;
