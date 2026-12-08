-- ============================================================
--  MEDS — Backend review fixes  (run AFTER supabase_setup_hardening.sql)
--  Safe to re-run. Why each part exists: docs/backend/REVIEW.md.
--  Run in: Supabase Dashboard → SQL Editor → New query.
-- ============================================================


-- 1. profiles.email ALWAYS MATCHES THE LOGIN EMAIL (review B2) ----------
-- Users could set their profile email to anyone's address. The admin page
-- shows it, and "make yourself admin" in supabase_setup_admin.sql matched on
-- it, so a user who copied the owner's email would be promoted too.
create or replace function public.guard_profile_privileges()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null or public.is_admin() then
    return new;
  end if;
  new.email := (select u.email from auth.users u where u.id = new.id);
  if tg_op = 'INSERT' then
    new.role   := 'user';
    new.status := 'active';
  else
    new.role   := old.role;
    new.status := old.status;
  end if;
  return new;
end;
$$;


-- 2. AVATARS: NO LISTING OF EVERY USER'S FOLDER (review B3) -------------
-- The public-read policy let anyone (even signed-out) LIST the bucket, which
-- leaks every user id. Public URLs keep working without it (bucket is public);
-- the app only lists its own folder when replacing/removing the avatar.
drop policy if exists "avatars_public_read" on storage.objects;
drop policy if exists "avatars_select_own" on storage.objects;
create policy "avatars_select_own" on storage.objects for select
  using (bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text);


-- 3. READINGS ARE DELETED WITH THEIR USER (review B4) -------------------
-- user_id was "on delete set null": deleting a login left that person's
-- emotion + heart-rate rows behind, anonymous but still readable by admins.
-- Found by target table, not by name; NOT VALID avoids rechecking every row under a lock.
do $$
declare c record;
begin
  for c in select conname from pg_constraint
    where conrelid = 'public.emotion_readings'::regclass and contype = 'f'
      and confrelid = 'auth.users'::regclass and confdeltype <> 'c'
  loop
    execute format('alter table public.emotion_readings drop constraint %I', c.conname);
  end loop;
  if not exists (select 1 from pg_constraint
    where conrelid = 'public.emotion_readings'::regclass and contype = 'f'
      and confrelid = 'auth.users'::regclass) then
    alter table public.emotion_readings add constraint emotion_readings_user_id_fkey
      foreign key (user_id) references auth.users(id) on delete cascade not valid;
  end if;
end $$;


-- 4. SELF-SERVICE ACCOUNT DELETION (review B5) --------------------------
-- The privacy policy promises "Delete account", but the app can only delete
-- rows; the login survived. Deleting auth.users cascades to profiles,
-- sessions, readings (part 3), notifications and rate-limit rows.
-- Avatar FILES are not removed by SQL: the app must remove them first
-- (AuthService._removeAvatarFiles), then call this.
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Not signed in';
  end if;
  delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;


-- 5. DROP DUPLICATE DELETE POLICIES (review B8) -------------------------
-- supabase_setup_profile_extras.sql re-creates these if it runs after the
-- hardening file; the unified *_delete policies already cover the same rules.
drop policy if exists "sessions_delete_own" on public.detection_sessions;
drop policy if exists "readings_delete_own" on public.emotion_readings;
drop policy if exists "profiles_delete_own" on public.profiles;


-- 6. SANE READING VALUES + SENSOR SOURCE (review B9, smartwatch) --------
-- NOT VALID = old rows are not re-checked. spo2 may be NULL (watches have
-- none). sensor_source follows hardware/SENSOR_CONTRACT.md `source.kind`;
-- NULL = camera only / old app versions.
alter table public.emotion_readings
  add column if not exists sensor_source text;

alter table public.emotion_readings drop constraint if exists emotion_readings_values_check;
-- No hr / spo2 limits: the app swallows save errors, so a rejected sensor
-- glitch would lose the whole reading without anyone noticing.
alter table public.emotion_readings add constraint emotion_readings_values_check check (
  confidence between 0 and 100
) not valid;

alter table public.emotion_readings drop constraint if exists emotion_readings_source_check;
alter table public.emotion_readings add constraint emotion_readings_source_check check (
  sensor_source in ('esp32', 'ble_hr', 'health_store', 'simulated')
) not valid;

-- 7. AVATAR UPLOAD LIMITS (review B7) -----------------------------------
-- The bucket is public and had no limits, so any account could host large or
-- arbitrary files on MEDS's storage quota. The app already shrinks avatars to
-- 800x800 JPEG (edit_profile_screen.dart:66), so 2 MB and image types are safe.
update storage.buckets
set file_size_limit = 2097152,
    allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp']
where id = 'avatars';

-- ============================================================
--  DONE. Then: supabase/tests -> npm test  (runs every file + checks).
-- ============================================================
