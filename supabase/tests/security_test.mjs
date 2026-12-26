// Runs every MEDS setup SQL file (in order) + the hardening file twice on a
// real Postgres (PGlite), with Supabase's auth/storage schemas stubbed, then
// checks the security rules as a normal user and as an admin.
// Run:  cd supabase/tests  &&  npm install  &&  npm test
// Re-run it after any change to a supabase_setup_*.sql file.
import { PGlite } from "@electric-sql/pglite";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";

const APP = process.argv[2] ?? fileURLToPath(new URL("../..", import.meta.url));
const db = new PGlite();

await db.exec(`
  create role anon nologin; create role authenticated nologin;
  create schema auth;
  create table auth.users (id uuid primary key, email text,
    raw_user_meta_data jsonb default '{}', banned_until timestamptz);
  create function auth.uid() returns uuid language sql stable as
    $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
  create schema storage;
  create table storage.buckets (id text primary key, name text, public boolean,
    file_size_limit bigint, allowed_mime_types text[]);
  create table storage.objects (id uuid primary key default gen_random_uuid(),
    bucket_id text, name text);
  alter table storage.objects enable row level security;
  create function storage.foldername(name text) returns text[] language sql
    immutable as $$ select string_to_array(name, '/') $$;
  -- Supabase's default grants
  grant usage on schema public, auth, storage to anon, authenticated;
  grant all on all tables in schema public, storage to anon, authenticated;
  grant all on all sequences in schema public to anon, authenticated;
  alter default privileges in schema public grant all on tables to anon, authenticated;
  alter default privileges in schema public grant all on sequences to anon, authenticated;
`);

const handMade = `
  -- policies made by hand in the dashboard; hardening must remove them
  create policy "allow_all" on public.emotion_readings using (true) with check (true);
  create policy "Allow public insert emotion readings" on public.emotion_readings for insert with check (true);
  create policy "Allow public read emotion readings" on public.emotion_readings for select using (true);
`;

const files = [
  "supabase_setup.sql", "supabase_setup_emotion_readings.sql",
  "supabase_setup_sessions.sql", "supabase_setup_admin.sql",
  "supabase_setup_user_analytics.sql", "supabase_setup_notifications.sql",
  "supabase_setup_session_summary.sql", "supabase_setup_session_review.sql",
  "supabase_setup_profile_extras.sql", "supabase_setup_registration_fields.sql",
  "supabase_setup_admin_user_mgmt.sql",
  "supabase_setup_hardening.sql", "supabase_setup_hardening.sql", // re-run safe?
  "supabase_setup_review_fixes.sql", "supabase_setup_review_fixes.sql",
  "supabase_setup_session_times.sql",
  "supabase_setup_session_modules.sql",
  "supabase_setup_web_push.sql",
  "supabase_setup_reading_ids.sql", "supabase_setup_reading_ids.sql", // re-run safe?
];
for (const f of files) {
  try { await db.exec(readFileSync(`${APP}/${f}`, "utf8"));
    if (f === "supabase_setup_emotion_readings.sql") await db.exec(handMade); }
  catch (e) { console.error(`FAILED in ${f}:`, e.message); process.exit(1); }
}
console.log("ok  all setup files + hardening (twice) ran");

// supabase/migrations/ must be the same SQL, in the same order, as the files above.
import { readdirSync } from "node:fs";
{
  const norm = (t) => t.replace(/\r\n/g, "\n");
  const unique = [...new Set(files)];
  const mig = readdirSync(`${APP}/supabase/migrations`).sort();
  assert.equal(mig.length, unique.length, "migrations count matches setup files");
  unique.forEach((f, i) => assert.equal(
    norm(readFileSync(`${APP}/supabase/migrations/${mig[i]}`, "utf8")),
    norm(readFileSync(`${APP}/${f}`, "utf8")),
    `migration ${mig[i]} differs from ${f}`));
  console.log("ok  supabase/migrations matches the setup files, in order");
}

const A = "00000000-0000-0000-0000-00000000000a"; // normal user
const B = "00000000-0000-0000-0000-00000000000b"; // admin
const C = "00000000-0000-0000-0000-00000000000c"; // victim for deletion

await db.exec(`insert into auth.users (id, email, raw_user_meta_data) values
  ('${A}','a@x.io','{"name":"Ann"}'), ('${B}','b@x.io','{}'), ('${C}','c@x.io','{}');
  update public.profiles set role = 'admin' where id = '${B}';`);

async function as(uid, sql, params = []) {
  await db.exec(`set role authenticated;
    select set_config('request.jwt.claim.sub', '${uid}', false);`);
  try { return await db.query(sql, params); }
  finally { await db.exec(`reset role; select set_config('request.jwt.claim.sub', '', false);`); }
}
async function rejects(uid, sql, label) {
  await assert.rejects(() => as(uid, sql), undefined, label);
  console.log("ok ", label);
}
const one = async (sql) => (await db.query(sql)).rows[0];
const check = (cond, label) => { assert.ok(cond, label); console.log("ok ", label); };

// --- 1. no self-promotion ---------------------------------------------------
await as(A, `update public.profiles set role = 'admin', name = 'Annie' where id = $1`, [A]);
let p = await one(`select role, name from public.profiles where id = '${A}'`);
check(p.role === "user" && p.name === "Annie", "user cannot make self admin; normal edit still saves");

await as(A, `delete from public.profiles where id = $1`, [A]);
await as(A, `insert into public.profiles (id, email, role) values ($1, 'a@x.io', 'admin')`, [A]);
p = await one(`select role from public.profiles where id = '${A}'`);
check(p.role === "user", "user cannot re-insert own profile as admin");
let res = await as(A, `update public.profiles set role = 'user' where id = $1`, [B]);
p = await one(`select role from public.profiles where id = '${B}'`);
check(res.affectedRows === 0 && p.role === "admin", "user cannot edit another user's profile");
await rejects(B, `update public.profiles set role = 'superuser' where id = '${A}'`,
  "unknown role values are rejected");

// --- 2. block -> auth ban, and a blocked user cannot unblock themselves ------
await as(B, `update public.profiles set status = 'blocked' where id = $1`, [A]);
let u = await one(`select banned_until from auth.users where id = '${A}'`);
check(u.banned_until !== null, "admin block sets the auth ban");
await as(A, `update public.profiles set status = 'active' where id = $1`, [A]);
p = await one(`select status from public.profiles where id = '${A}'`);
check(p.status === "blocked", "blocked user cannot unblock self");
await as(B, `update public.profiles set status = 'active' where id = $1`, [A]);
u = await one(`select banned_until from auth.users where id = '${A}'`);
check(u.banned_until === null, "admin unblock lifts the auth ban");

// --- 3. sessions / readings isolation ---------------------------------------
const sA = (await as(A, `insert into public.detection_sessions (user_id) values ($1) returning session_id`, [A])).rows[0].session_id;
const sB = (await as(B, `insert into public.detection_sessions (user_id) values ($1) returning session_id`, [B])).rows[0].session_id;
await as(A, `insert into public.emotion_readings (emotion, confidence, user_id, session_id) values ('happy', 0.9, $1, $2)`, [A, sA]);
await as(A, `insert into public.emotion_readings (emotion, confidence, user_id) values ('sad', 0.8, $1)`, [A]);
await as(B, `insert into public.emotion_readings (emotion, confidence, user_id, session_id) values ('calm', 0.7, $1, $2)`, [B, sB]);
console.log("ok  own readings insert (with and without session)");
await rejects(A, `insert into public.emotion_readings (emotion, confidence, user_id, session_id) values ('x', 0.5, '${A}', '${sB}')`,
  "user cannot attach a reading to someone else's session");
await rejects(A, `insert into public.emotion_readings (emotion, confidence, user_id) values ('x', 0.5, '${B}')`,
  "user cannot insert a reading as someone else");
await rejects(A, `insert into public.notifications (user_id, session_id, type, title, message) values ('${A}', '${sB}', 't', 't', 'm')`,
  "user cannot attach a notification to someone else's session");

let n = (await as(A, `select count(*)::int c from public.emotion_readings`)).rows[0].c;
check(n === 2, "user reads only own readings");
n = (await as(B, `select count(*)::int c from public.emotion_readings`)).rows[0].c;
check(n === 3, "admin reads all readings");
const extra = (await db.query(`select policyname from pg_policies where tablename = 'emotion_readings'
  and permissive = 'PERMISSIVE'
  and policyname not in ('readings_select', 'readings_insert', 'readings_delete')`)).rows;
check(extra.length === 0, "no other policies remain on readings");
await db.exec(`set role anon`);
const seen = await db.query(`select * from public.emotion_readings`).then((x) => x.rows.length, () => 0);
await db.exec(`reset role`);
check(seen === 0, "signed-out callers read no readings");
n = (await as(A, `select count(*)::int c from public.profiles`)).rows[0].c;
check(n === 1, "user reads only own profile");
n = (await as(B, `select count(*)::int c from public.profiles`)).rows[0].c;
check(n === 3, "admin reads all profiles");

let r = await as(A, `update public.detection_sessions set notes = 'hack' where session_id = $1`, [sB]);
check(r.affectedRows === 0, "user cannot update someone else's session");
r = await as(B, `update public.detection_sessions set status = 'completed' where session_id = $1`, [sA]);
check(r.affectedRows === 1, "admin can heal another user's session");
await rejects(A, `update public.detection_sessions set user_id = '${B}' where session_id = '${sA}'`,
  "user cannot hand a session to someone else");
r = await as(A, `delete from public.detection_sessions where session_id = $1`, [sB]);
let r2 = await as(A, `delete from public.emotion_readings where session_id = $1`, [sB]);
check(r.affectedRows === 0 && r2.affectedRows === 0, "user cannot delete someone else's session or readings");
// Same order as the app: readings first, then the session.
r2 = await as(B, `delete from public.emotion_readings where session_id = $1`, [sA]);
r = await as(B, `delete from public.detection_sessions where session_id = $1`, [sA]);
check(r2.affectedRows === 1 && r.affectedRows === 1, "admin can delete a user's session and its readings");

// --- 4. storage -------------------------------------------------------------
await as(A, `insert into storage.objects (bucket_id, name) values ('avatars', '${A}/avatar.png')`);
console.log("ok  user uploads into own avatar folder");
await rejects(A, `insert into storage.objects (bucket_id, name) values ('avatars', '${B}/avatar.png')`,
  "user cannot upload into another user's folder");

// --- 5. rate limits ---------------------------------------------------------
const take = async (uid, kind, max) =>
  (await as(uid, `select public.take_rate_limit($1, $2) ok`, [kind, max])).rows[0].ok;
const got = [await take(A, "ai", 2), await take(A, "ai", 2), await take(A, "ai", 2)];
check(JSON.stringify(got) === "[true,true,false]", "rate limit allows 2 then blocks the 3rd");
check(await take(A, "email", 2) === true, "rate limit counts each kind separately");
check(await take(B, "ai", 2) === true, "rate limit is per user");
n = (await as(A, `select count(*)::int c from public.rate_limit_events`)).rows[0].c;
check(n === 0, "clients cannot read the rate-limit table");
await db.exec(`set role anon`);
await assert.rejects(() => db.query(`select public.take_rate_limit('ai', 5)`));
await db.exec(`reset role`);
console.log("ok  signed-out (anon) callers cannot use the limiter");

check(await take(A, "other", 5) === false, "rate limit refuses unknown kinds");
n = (await db.query(`select count(*)::int c from public.rate_limit_events where kind = 'other'`)).rows[0].c;
check(n === 0, "refused kinds store nothing");
const many = [];
for (let i = 0; i < 12; i++) many.push(await take(C, "email", 1000000));
check(many.filter(Boolean).length === 10, "rate limit maximum is capped on the server");

// --- review note ------------------------------------------------------------
const sN = (await as(A, `insert into public.detection_sessions (user_id, review_note) values ($1, 'mine') returning session_id`, [A])).rows[0].session_id;
const note = () => one(`select review_note, flagged_for_review, ai_summary_status, notes from public.detection_sessions where session_id = '${sN}'`);
check((await note()).review_note === null, "user cannot set a review note on insert");
await as(B, `update public.detection_sessions set review_note = 'follow up' where session_id = $1`, [sN]);
await as(A, `update public.detection_sessions set review_note = '', flagged_for_review = true,
  ai_summary_status = 'completed', notes = 'n' where session_id = $1`, [sN]);
const s = await note();
check(s.review_note === "follow up", "user cannot change the admin's review note");
check(s.flagged_for_review === true && s.ai_summary_status === "completed" && s.notes === "n",
  "the user's normal session saves still work");

// --- 6. admin delete still works, only for admins ---------------------------
await rejects(A, `select public.admin_delete_user('${C}')`, "non-admin cannot delete users");
await as(B, `select public.admin_delete_user($1)`, [C]);
n = (await db.query(`select count(*)::int c from auth.users where id = '${C}'`)).rows[0].c;
check(n === 0, "admin delete removes the auth login");

// --- session times (issue #14) ----------------------------------------------
const times = async (id) => one(`select end_time >= start_time as ok, end_time = start_time as zero,
  end_time from public.detection_sessions where session_id = '${id}'`);
const sT = (await as(A, `insert into public.detection_sessions (user_id) values ($1) returning session_id`, [A])).rows[0].session_id;
await as(A, `update public.detection_sessions set end_time = now() - interval '1 hour', status = 'completed' where session_id = $1`, [sT]);
check((await times(sT)).ok, "an end time before the start is corrected when saved");
await as(A, `update public.detection_sessions set end_time = start_time + interval '5 minutes' where session_id = $1`, [sT]);
check((await times(sT)).zero === false && (await times(sT)).ok, "a normal end time is kept as sent");
// A row stored before the fix: write it with the trigger off, then run the file.
await db.exec(`alter table public.detection_sessions disable trigger sessions_fix_end_time;
  update public.detection_sessions set end_time = start_time - interval '1 hour' where session_id = '${sT}';
  alter table public.detection_sessions enable trigger sessions_fix_end_time;`);
await db.exec(readFileSync(`${APP}/supabase_setup_session_times.sql`, "utf8"));
check((await times(sT)).zero, "an already stored bad row is repaired");

// --- resent readings (issue #158) -------------------------------------------
const rid = "00000000-0000-4000-8000-000000000001";
const send = (uid) => as(uid, `insert into public.emotion_readings (emotion, confidence, user_id, client_id)
  values ('Happy', 0.5, $1, $2) on conflict (user_id, client_id) do nothing`, [uid, rid]);
await send(A);
await send(A); // the resend: no error, no second row
await send(B);
check((await one(`select count(*)::int c from public.emotion_readings where client_id = '${rid}'`)).c === 2,
  "a resent reading is stored once, per user");

// --- limits and consent date ------------------------------------------------
await as(A, `update public.profiles set name = repeat('n', 5000), consent_at = '2000-01-01' where id = $1`, [A]);
p = await one(`select length(name) len, consent_at > now() - interval '1 hour' fresh from public.profiles where id = '${A}'`);
check(p.len === 100 && p.fresh === true, "long names are cut and consent cannot be back-dated");
await rejects(A, `insert into public.emotion_readings (emotion, confidence, user_id) values (repeat('e', 33), 0.5, '${A}')`,
  "oversized emotion text is refused");

// --- website push subscriptions: own browsers only ---------------------------
await as(A, `insert into public.push_subscriptions (endpoint, user_id, p256dh, auth) values ('https://push/a', '${A}', 'p', 'k')`);
await db.exec(`insert into public.push_subscriptions (endpoint, user_id, p256dh, auth) values ('https://push/b', '${B}', 'p', 'k')`);
await rejects(A, `insert into public.push_subscriptions (endpoint, user_id, p256dh, auth) values ('https://push/x', '${B}', 'p', 'k')`,
  "user cannot add a push subscription for someone else");
r = await as(A, `select endpoint from public.push_subscriptions`);
r2 = await as(A, `delete from public.push_subscriptions where endpoint = 'https://push/b'`);
check(r.rows.length === 1 && r.rows[0].endpoint === "https://push/a" && r2.affectedRows === 0,
  "user sees and deletes only own push subscriptions");
await rejects(A, `update public.push_subscriptions set user_id = '${B}' where endpoint = 'https://push/a'`,
  "user cannot hand a push subscription to someone else");

// --- blocked users with a still-valid token ---------------------------------
await db.exec(`update public.profiles set status = 'blocked' where id = '${A}'`);
await rejects(A, `insert into public.detection_sessions (user_id) values ('${A}')`,
  "blocked user cannot add data");
r = await as(A, `delete from public.profiles where id = $1`, [A]);
r2 = await as(A, `update public.detection_sessions set notes = 'x' where user_id = $1`, [A]);
check(r.affectedRows === 0 && r2.affectedRows === 0, "blocked user cannot delete the profile or edit rows");
check(await take(A, "email", 10) === false, "blocked user gets no email or AI allowance");
await db.exec(`update public.profiles set status = 'blocked' where id = '${B}'`);
n = (await as(B, `select count(*)::int c from public.profiles`)).rows[0].c;
check(n === 1, "blocked admin sees only own profile");

// the checks below need both test users active again
await db.exec(`update public.profiles set status = 'active' where id in ('${A}', '${B}')`);

// --- 7. review fixes (supabase_setup_review_fixes.sql) -----------------------
await as(A, `update public.profiles set email = 'b@x.io' where id = $1`, [A]);
p = await one(`select email from public.profiles where id = '${A}'`);
check(p.email === "a@x.io", "user cannot change profile email to someone else's");

await as(B, `insert into storage.objects (bucket_id, name) values ('avatars', '${B}/avatar.png')`);
n = (await as(A, `select count(*)::int c from storage.objects where bucket_id = 'avatars'`)).rows[0].c;
check(n === 1, "user lists only own avatar folder");
await db.exec(`set role anon`);
n = (await db.query(`select count(*)::int c from storage.objects`)).rows[0].c;
await db.exec(`reset role`);
check(n === 0, "signed-out callers cannot list the avatars bucket");

const bkt = await one(`select file_size_limit, allowed_mime_types from storage.buckets where id = 'avatars'`);
check(Number(bkt.file_size_limit) === 2097152 && bkt.allowed_mime_types.includes("image/jpeg") && !bkt.allowed_mime_types.includes("text/html"),
  "avatars bucket has a size limit and only allows images");

await rejects(A, `insert into public.emotion_readings (emotion, confidence, user_id) values ('x', 150, '${A}')`,
  "confidence above 100 is rejected");
await rejects(A, `insert into public.emotion_readings (emotion, confidence, user_id, sensor_source) values ('x', 50, '${A}', 'toaster')`,
  "unknown sensor_source is rejected");
await as(A, `insert into public.emotion_readings (emotion, confidence, hr, spo2, user_id, sensor_source) values ('calm', 50, 72, null, $1, 'ble_hr')`, [A]);
console.log("ok  smartwatch reading (spo2 null, source ble_hr) saves");

await db.exec(`set role anon`);
await assert.rejects(() => db.query(`select public.delete_my_account()`));
await db.exec(`reset role`);
console.log("ok  signed-out callers cannot use delete_my_account");
await as(A, `select public.delete_my_account()`);
const left = await one(`select
  (select count(*) from auth.users where id = '${A}')::int u,
  (select count(*) from public.profiles where id = '${A}')::int p,
  (select count(*) from public.detection_sessions where user_id = '${A}')::int s,
  (select count(*) from public.emotion_readings where user_id = '${A}')::int r,
  (select count(*) from public.rate_limit_events where user_id = '${A}')::int l`);
check(Object.values(left).every((v) => v === 0), "delete_my_account removes login, profile, sessions, readings, limits");
n = (await db.query(`select count(*)::int c from auth.users where id = '${B}'`)).rows[0].c;
check(n === 1, "delete_my_account leaves other users alone");

// --- 8. re-running hardening after the fixes must not undo them --------------
// (AI_SETUP.md tells people to run supabase_setup_hardening.sql; it says safe to re-run.)
const D = "00000000-0000-0000-0000-00000000000d";
await db.exec(`insert into auth.users (id, email, raw_user_meta_data) values ('${D}','d@x.io','{}')`);
await db.exec(readFileSync(`${APP}/supabase_setup_hardening.sql`, "utf8"));
await as(D, `update public.profiles set email = 'b@x.io' where id = $1`, [D]);
p = await one(`select email from public.profiles where id = '${D}'`);
check(p.email === "d@x.io", "re-running hardening keeps the profile email lock");
n = (await as(D, `select count(*)::int c from storage.objects where bucket_id = 'avatars'`)).rows[0].c;
check(n === 0, "re-running hardening keeps avatar listing limited to own folder");

await db.exec(`alter table public.emotion_readings drop constraint emotion_readings_user_id_fkey;
  alter table public.emotion_readings add constraint other_name
    foreign key (user_id) references auth.users(id) on delete set null;`);
await db.exec(readFileSync(`${APP}/supabase_setup_review_fixes.sql`, "utf8"));
const fks = (await db.query(`select confdeltype from pg_constraint where contype = 'f'
  and conrelid = 'public.emotion_readings'::regclass and confrelid = 'auth.users'::regclass`)).rows;
check(fks.length === 1 && fks[0].confdeltype === "c", "readings keep one cascading user key, whatever its old name");

console.log("\nALL CHECKS PASSED");
