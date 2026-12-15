// Runs the two Edge Function request handlers in Node with every outside call
// stubbed (no network, no keys), and checks what they refuse and what they send.
import { readFileSync } from "node:fs";
import { stripTypeScriptTypes } from "node:module";
import assert from "node:assert/strict";

const sent = [];
function load(name, user, create) {
  const source = readFileSync(new URL(`../functions/${name}/index.ts`, import.meta.url), "utf8");
  const js = stripTypeScriptTypes(source).replace(/^import .*$/gm, "");
  let handler;
  const Deno = { serve: (h) => (handler = h), env: { get: (k) => (k === "EMAIL_PROVIDER" ? "resend" : "stub") } };
  const createClient = () => ({
    auth: { getUser: async () => ({ data: { user }, error: null }) },
    rpc: async () => ({ data: true, error: null }),
  });
  class Anthropic {
    static APIError = class extends Error {};
    messages = {
      create: async (req) => {
        sent.push(req);
        if (create) return create(Anthropic);
        return { stop_reason: "end_turn", content: [{ type: "text", text: "{}" }] };
      },
    };
  }
  const fetch = async (_url, init) => {
    sent.push(JSON.parse(init.body));
    return { ok: true };
  };
  new Function("Deno", "createClient", "Anthropic", "fetch", js)(Deno, createClient, Anthropic, fetch);
  const call = async (body) => {
    const res = await handler(new Request("http://local", {
      method: "POST", headers: { Authorization: "stub" }, body: JSON.stringify(body),
    }));
    call.error = (await res.clone().json()).error;
    return res.status;
  };
  return call;
}

const me = { id: "u", email: "a@x.io", email_confirmed_at: "2026-01-01" };
const files = [{ filename: "meds.csv", contentBase64: "YQ==" }];
const mail = load("send-data-email", me);

assert.equal(await mail({ to: "other@x.io", attachments: files }), 403);
assert.equal(sent.length, 0);
assert.equal(await load("send-data-email", { ...me, email_confirmed_at: null })({ to: me.email, attachments: files }), 403);
assert.equal(await mail({ to: "A@X.io", subject: "custom", message: "custom note", attachments: files }), 200);
assert.equal(sent[0].subject, "Your MEDS data export");
assert.ok(!sent[0].html.includes("custom note"));
console.log("ok  email: own confirmed address only, fixed subject, no free text");

sent.length = 0;
const ai = load("ai-proxy", me);
assert.equal(await ai({ system: "s", prompt: "p", schema: { d: "x".repeat(30_000) } }), 413);
assert.equal(sent.length, 0);
assert.equal(await ai({ system: "s", prompt: "p", schema: { type: "object" } }), 200);
console.log("ok  ai: the response schema counts toward the size limit");

// Each failure says what went wrong, and never names a secret or a file.
const ask = { system: "s", prompt: "p", schema: { type: "object" } };
const apiError = (status, message) => (A) => {
  throw Object.assign(new A.APIError(message), { status });
};
for (const [create, code, want] of [
  [() => ({ stop_reason: "max_tokens", content: [] }), 502, /cut off/],
  [apiError(401, "invalid x-api-key"), 502, /not set up correctly/],
  [apiError(400, "Your credit balance is too low"), 502, /usage limit/],
  [apiError(429, "rate"), 429, /rate limit/],
]) {
  const run = load("ai-proxy", me, create);
  assert.equal(await run(ask), code);
  assert.match(run.error, want);
  assert.doesNotMatch(run.error, /ANTHROPIC|\.sql|key/i);
}
console.log("ok  ai: each failure gets its own reason");

// web-push: only the database webhook may send, only to that user's browsers,
// only the cross-device types; gone browsers are removed.
const pushed = [], removed = [];
function loadPush(env) {
  const source = readFileSync(new URL("../functions/web-push/index.ts", import.meta.url), "utf8");
  const js = stripTypeScriptTypes(source).replace(/^import .*$/gm, "");
  let handler;
  const Deno = { serve: (h) => (handler = h), env: { get: (k) => env[k] } };
  const subs = { u: [{ endpoint: "e1", p256dh: "p", auth: "a" }, { endpoint: "gone", p256dh: "p", auth: "a" }] };
  const createClient = () => ({ from: () => ({
    select: () => ({ eq: async (_col, uid) => ({ data: subs[uid] ?? [], error: null }) }),
    delete: () => ({ eq: async (_col, endpoint) => { removed.push(endpoint); return { error: null }; } }),
  }) });
  const webpush = {
    setVapidDetails() {},
    sendNotification: async (sub, payload) => {
      if (sub.endpoint === "gone") throw Object.assign(new Error("gone"), { statusCode: 410 });
      pushed.push({ to: sub.endpoint, ...JSON.parse(payload) });
    },
  };
  new Function("Deno", "createClient", "webpush", js)(Deno, createClient, webpush);
  return async (method, auth, body) => {
    const res = await handler(new Request("http://local", {
      method, headers: auth ? { Authorization: auth } : {}, body: body && JSON.stringify(body),
    }));
    return { status: res.status, body: await res.json() };
  };
}
const keys = { VAPID_PUBLIC_KEY: "pub", VAPID_PRIVATE_KEY: "priv", SUPABASE_SERVICE_ROLE_KEY: "svc", SUPABASE_URL: "x" };
const row = (type, user_id = "u") => ({ record: { notification_id: "n1", user_id, type, title: "Session complete", message: "m", deep_link: "meds://session/s" } });

assert.equal((await loadPush({})("GET")).status, 503);
const push = loadPush(keys);
assert.deepEqual((await push("GET")).body, { publicKey: "pub" });
assert.equal((await push("POST", "Bearer user-jwt", row("sessionCompleted"))).status, 403);
assert.equal((await push("POST", "Bearer svc", row("sensorDisconnected"))).body.sent, 0);
assert.equal((await push("POST", "Bearer svc", row("sessionCompleted", "someone-else"))).body.sent, 0);
assert.equal(pushed.length, 0);
assert.equal((await push("POST", "Bearer svc", row("sessionCompleted"))).body.sent, 1);
assert.deepEqual(pushed, [{ to: "e1", title: "Session complete", body: "m", tag: "n1", deepLink: "meds://session/s" }]);
assert.deepEqual(removed, ["gone"]);
console.log("ok  web-push: webhook only, own browsers, cross-device types, gone ones removed");
