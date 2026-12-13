-- ============================================================
--  Sessions with face, heart rate or voice alone (MEDS #90).
--  NOT RUN YET. The app works without it.
--
--  RELEASE ORDER: installed apps up to this change read `emotion` and
--  `confidence` as never null and fail on a null row. Ship the app that
--  tolerates nulls first; only a later release may write nulls, `source`
--  and `modules`. Until then the app stores '—' and 0 for "no emotion".
-- ============================================================

alter table public.emotion_readings
  alter column emotion drop not null,
  alter column confidence drop not null;

-- Which signal named the emotion; null when none did.
alter table public.emotion_readings
  add column if not exists source text;

alter table public.emotion_readings
  drop constraint if exists emotion_readings_source_check;
alter table public.emotion_readings
  add constraint emotion_readings_source_check
  check (source is null or source in ('face', 'voice'));

-- Signals chosen for the session: any of 'face', 'heart', 'voice'.
alter table public.detection_sessions
  add column if not exists modules text[];

alter table public.detection_sessions
  drop constraint if exists detection_sessions_modules_check;
alter table public.detection_sessions
  add constraint detection_sessions_modules_check
  check (modules is null or modules <@ array['face', 'heart', 'voice']::text[]);
