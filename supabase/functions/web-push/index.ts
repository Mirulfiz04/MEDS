// Website server push: sends a user's new notification to every browser they
// allowed MEDS notifications in (public.push_subscriptions), so it shows
// while the site is closed. Off until the VAPID keys are set (docs/WEB.md).
//
//   GET  -> { publicKey }: the website subscribes with it.
//   POST -> from the Database Webhook on notifications INSERT
//           ({ type, table, record }), with the service-role key.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
// @deno-types="npm:@types/web-push@3"
import webpush from "npm:web-push@3.6.7";

// Sensor and camera alerts belong to the device running the session.
const PUSHED = ["sessionCompleted", "aiSummaryReady", "aiSummaryFailed", "weeklyTrend"];

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  const publicKey = Deno.env.get("VAPID_PUBLIC_KEY");
  const privateKey = Deno.env.get("VAPID_PRIVATE_KEY");
  if (!publicKey || !privateKey) {
    return json({ error: "Web push is not set up." }, 503);
  }
  if (req.method === "GET") return json({ publicKey });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);

  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  if (req.headers.get("Authorization") !== `Bearer ${serviceKey}`) {
    return json({ error: "Forbidden." }, 403);
  }

  const { record } = await req.json();
  if (!record?.user_id || !PUSHED.includes(record.type)) return json({ sent: 0 });

  const db = createClient(Deno.env.get("SUPABASE_URL")!, serviceKey);
  const { data: subs, error } = await db
    .from("push_subscriptions")
    .select("endpoint, p256dh, auth")
    .eq("user_id", record.user_id);
  if (error) return json({ error: error.message }, 500);

  webpush.setVapidDetails(
    Deno.env.get("VAPID_SUBJECT") ?? "https://mirulfiz04.github.io/MEDS/",
    publicKey,
    privateKey,
  );
  // web/push/sw.js shows it; the tag replaces the open site's own copy.
  const payload = JSON.stringify({
    title: record.title,
    body: record.message,
    tag: record.notification_id,
    deepLink: record.deep_link,
  });

  let sent = 0;
  for (const s of subs ?? []) {
    try {
      await webpush.sendNotification(
        { endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } },
        payload,
        { TTL: 24 * 60 * 60 },
      );
      sent++;
    } catch (e) {
      const status = (e as { statusCode?: number }).statusCode;
      // Gone: the browser unsubscribed (signed out) or cleared the site.
      if (status === 404 || status === 410) {
        await db.from("push_subscriptions").delete().eq("endpoint", s.endpoint);
      } else {
        console.error("push failed", status, (e as Error).message);
      }
    }
  }
  return json({ sent });
});

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
