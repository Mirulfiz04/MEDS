-- ============================================================
--  MEDS — Website server push (browser push subscriptions)
--  Run this AFTER supabase_setup_notifications.sql.
--  Safe to re-run (IF NOT EXISTS / DROP POLICY IF EXISTS).
--  Run in: Supabase Dashboard → SQL Editor → New query.
--  The rest of the setup (keys, webhook) is in docs/WEB.md, "Server push".
-- ============================================================

-- One row per browser that allowed MEDS notifications while signed in.
-- The web-push Edge Function sends a user's new notifications to their rows.
create table if not exists public.push_subscriptions (
  endpoint   text primary key,   -- the browser's push service URL
  user_id    uuid not null references auth.users(id) on delete cascade,
  p256dh     text not null,      -- the browser's encryption keys
  auth       text not null,
  created_at timestamptz default now()
);

create index if not exists push_subscriptions_user_idx
  on public.push_subscriptions(user_id);

alter table public.push_subscriptions enable row level security;

-- Each user manages only their own browsers (the function uses the service role).
drop policy if exists "push_subscriptions_select_own" on public.push_subscriptions;
create policy "push_subscriptions_select_own"
  on public.push_subscriptions for select
  using (auth.uid() = user_id);

drop policy if exists "push_subscriptions_insert_own" on public.push_subscriptions;
create policy "push_subscriptions_insert_own"
  on public.push_subscriptions for insert
  with check (auth.uid() = user_id);

drop policy if exists "push_subscriptions_update_own" on public.push_subscriptions;
create policy "push_subscriptions_update_own"
  on public.push_subscriptions for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "push_subscriptions_delete_own" on public.push_subscriptions;
create policy "push_subscriptions_delete_own"
  on public.push_subscriptions for delete
  using (auth.uid() = user_id);
