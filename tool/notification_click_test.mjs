// Real-click test for website notifications. Browsers give automation no way
// to click an OS notification, so a person does it: this opens Chrome on the
// built website, shows a notification, waits for the click, then checks the
// app opened the notification's page. Exit code 0 = both cases passed.
//
//   flutter build web
//   node tool/notification_click_test.mjs [site-url] [chrome.exe]
//
// Without site-url it serves build/web itself.
// Case 1, site open: the click must route the open site to Session Details.
// Case 2, site closed: the click must open the site on ?deeplink= and land
// on Session Details. Needs OS notifications allowed for Chrome.
import { spawn } from "node:child_process";
import { mkdtempSync, readFileSync } from "node:fs";
import { createServer } from "node:http";
import { tmpdir } from "node:os";
import { extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

let server;
if (!process.argv[2]) {
  const root = fileURLToPath(new URL("../build/web/", import.meta.url));
  const types = { ".html": "text/html", ".js": "text/javascript", ".mjs": "text/javascript", ".json": "application/json",
    ".wasm": "application/wasm", ".png": "image/png", ".svg": "image/svg+xml", ".css": "text/css" };
  server = createServer((req, res) => {
    const path = normalize(decodeURIComponent(new URL(req.url, "http://x").pathname)).replace(/^([\\/])+/, "");
    try {
      const body = readFileSync(join(root, path.endsWith("/") || !path ? join(path, "index.html") : path));
      res.writeHead(200, { "Content-Type": types[extname(path) || ".html"] ?? "application/octet-stream" }).end(body);
    } catch { res.writeHead(404).end(); }
  });
  await new Promise((ok, fail) => server.once("error", fail).listen(8796, "127.0.0.1", ok)).catch((e) => {
    console.log(`FAIL: cannot serve on 127.0.0.1:8796 (${e.code}). Is another click test still running?`);
    process.exit(1);
  });
}
try { await fetch(`http://127.0.0.1:9341/json/version`); console.log("FAIL: port 9341 is in use (an earlier test Chrome?). Close it and retry."); process.exit(1); } catch {}
const site = (process.argv[2] ?? "http://127.0.0.1:8796/").replace(/\/?$/, "/");
const chromePath = process.argv[3] ?? "C:/Program Files/Google/Chrome/Application/chrome.exe";
const port = 9341;
// Chrome's own popups, not Windows toasts: a toast click goes to the default
// Chrome profile, never to this temporary one, so the test could not see it.
const chrome = spawn(chromePath, [`--remote-debugging-port=${port}`, "--no-first-run",
  "--disable-features=NativeNotifications,SystemNotifications",
  `--user-data-dir=${mkdtempSync(join(tmpdir(), "meds-click-"))}`, "about:blank"], { stdio: "ignore" });
process.on("SIGINT", () => { chrome.kill(); process.exit(130); });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

let wsUrl;
for (let i = 0; i < 60 && !wsUrl; i++) {
  try { wsUrl = (await (await fetch(`http://127.0.0.1:${port}/json/version`)).json()).webSocketDebuggerUrl; } catch { await sleep(250); }
}
const ws = new WebSocket(wsUrl);
await new Promise((r) => ws.addEventListener("open", r));
let nextId = 0; const pending = new Map();
ws.addEventListener("message", (e) => { const m = JSON.parse(e.data); pending.get(m.id)?.(m); });
const cdp = (method, params = {}, sessionId) => new Promise((done, fail) => {
  const id = ++nextId;
  pending.set(id, (m) => (m.error ? fail(new Error(`${method}: ${m.error.message}`)) : done(m.result)));
  ws.send(JSON.stringify({ id, method, params, sessionId }));
});
const attach = async (targetId) => (await cdp("Target.attachToTarget", { targetId, flatten: true })).sessionId;
const evaluate = async (sessionId, expression) => {
  const r = await cdp("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true }, sessionId);
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text);
  return r.result.value;
};
// Flutter draws to a canvas; its accessibility tree has the screen's text.
const screenText = (s) => evaluate(s, `(() => {
  document.querySelector('flt-semantics-placeholder')?.click();
  return [...document.querySelectorAll('flt-semantics')].map((e) => e.getAttribute('aria-label') || e.textContent).join(' | ');
})()`);
const waitFor = async (what, check, seconds) => {
  for (let i = 0; i < seconds * 2; i++) { const v = await check(); if (v) return v; await sleep(500); }
  throw new Error(`timed out waiting for ${what}`);
};
const openSite = async () => {
  const { targetId } = await cdp("Target.createTarget", { url: site });
  const s = await attach(targetId);
  await waitFor("the site to load", () => evaluate(s, "!!window.medsPush && !!document.querySelector('flutter-view, flt-glass-pane')"), 60);
  await sleep(3000); // Flutter's first frame + LocalNotifications.init
  return { targetId, s };
};
// The app's own show, then the same notification again with requireInteraction:
// Chrome's popups otherwise vanish after ~8 s with nowhere to find them.
const show = (s, body, deepLink) => evaluate(s, `(async () => {
  const tag = ${JSON.stringify(deepLink)};
  await medsPush.show('MEDS click test', ${JSON.stringify(body)}, tag, tag);
  const r = await navigator.serviceWorker.getRegistration(new URL('push/', document.baseURI).href);
  const [n] = await r.getNotifications({ tag });
  await r.showNotification(n.title, { body: n.body, icon: n.icon, tag, data: n.data, requireInteraction: true });
})()`);

const results = {};
try {
  await cdp("Browser.grantPermissions", { origin: new URL(site).origin, permissions: ["notifications"] });

  // Case 1: site open.
  const open = await openSite();
  await show(open.s, "Click me: the site is open", "meds://session/click-test-open");
  console.log("\n>>> CLICK the 'MEDS click test' notification (site open). Waiting 300 s...");
  console.log("    (It is Chrome's own popup, bottom right of the screen. Click its text, not the X.)");
  await waitFor("Session Details on the open site", async () => (await screenText(open.s)).includes("Session Details"), 300);
  results.siteOpen = "PASS: the click opened Session Details on the open site";
  console.log(results.siteOpen);

  // Case 2: site closed (the tab is gone; the browser and its service worker stay).
  await show(open.s, "Click me: the site is closed", "meds://session/click-test-closed");
  await sleep(1000);
  await cdp("Target.closeTarget", { targetId: open.targetId });
  console.log("\n>>> CLICK the second 'MEDS click test' notification (site closed). Waiting 300 s...");
  const reopened = await waitFor("the site to reopen", async () =>
    (await cdp("Target.getTargets")).targetInfos.find((t) => t.type === "page" && t.url.includes("deeplink=meds%3A%2F%2Fsession%2Fclick-test-closed")), 300);
  const s2 = await attach(reopened.targetId);
  await waitFor("Session Details on the reopened site", async () => (await screenText(s2)).includes("Session Details"), 60);
  results.siteClosed = `PASS: the click opened ${reopened.url} on Session Details`;
  console.log(results.siteClosed);
} catch (e) {
  results.error = e.message;
  console.log("FAIL:", e.message);
} finally {
  ws.close(); chrome.kill(); server?.close();
  process.exitCode = results.error ? 1 : 0;
}
