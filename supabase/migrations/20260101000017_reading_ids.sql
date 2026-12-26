-- ============================================================
--  MEDS — A resent reading is stored once  (issue #158)
--  The app gives each reading an id; a write that timed out but still
--  arrived is then ignored when it is sent again.
--  Run after supabase_setup_hardening.sql. Safe to re-run.
--  Until it is run the app saves readings as before.
-- ============================================================

alter table public.emotion_readings add column if not exists client_id uuid;

-- Rows without an id (older app versions) never count as repeats.
create unique index if not exists emotion_readings_client_id_idx
  on public.emotion_readings (user_id, client_id);

-- so the API sees the new column at once
notify pgrst, 'reload schema';
