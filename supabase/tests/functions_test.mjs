// Runs the two Edge Function request handlers in Node with every outside call
// stubbed (no network, no keys), and checks what they refuse and what they send.
import { readFileSync } from "node:fs";
import { stripTypeScriptTypes } from "node:module";
import assert from "node:assert/strict";

const sent = [];
function load(name, user) {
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
        return { stop_reason: "end_turn", content: [{ type: "text", text: "{}" }] };
      },
    };
  }
  const fetch = async (_url, init) => {
    sent.push(JSON.parse(init.body));
    return { ok: true };
  };
  new Function("Deno", "createClient", "Anthropic", "fetch", js)(Deno, createClient, Anthropic, fetch);
  return async (body) => (await handler(new Request("http://local", {
    method: "POST", headers: { Authorization: "stub" }, body: JSON.stringify(body),
  }))).status;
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
