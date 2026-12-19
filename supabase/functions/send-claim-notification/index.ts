import { cert, getApps, initializeApp } from "npm:firebase-admin@14.5.1/app";
import { getMessaging } from "npm:firebase-admin@14.5.1/messaging";
import { createClient } from "npm:@supabase/supabase-js@2.119.2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function keyFromEnv(jsonName: string, legacyName: string) {
  const raw = Deno.env.get(jsonName);
  if (!raw) return Deno.env.get(legacyName) ?? "";
  try {
    const parsed = JSON.parse(raw);
    if (typeof parsed === "string") return parsed;
    return parsed.default ?? parsed[Object.keys(parsed)[0]] ?? "";
  } catch {
    return "";
  }
}

function firebaseMessaging() {
  let app = getApps().find((candidate) => candidate.name === "temubarang-push");
  if (!app) {
    const raw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
    if (!raw) throw new Error("FIREBASE_SERVICE_ACCOUNT belum diatur");
    const serviceAccount = JSON.parse(raw);
    app = initializeApp(
      { credential: cert(serviceAccount) },
      "temubarang-push",
    );
  }
  return getMessaging(app);
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response(null, { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return json({ error: "Method tidak diizinkan" }, 405);
  }

  const authorization = request.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return json({ error: "Pengguna harus masuk" }, 401);
  }

  const body = await request.json().catch(() => null);
  const claimId = body?.claim_id;
  const reportId = body?.report_id;
  const uuidPattern =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
  if (
    typeof claimId !== "string" ||
    typeof reportId !== "string" ||
    !uuidPattern.test(claimId) ||
    !uuidPattern.test(reportId)
  ) {
    return json({ error: "Data klaim tidak valid" }, 400);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const publishableKey = keyFromEnv(
    "SUPABASE_PUBLISHABLE_KEYS",
    "SUPABASE_ANON_KEY",
  );
  const serviceRoleKey = keyFromEnv(
    "SUPABASE_SECRET_KEYS",
    "SUPABASE_SERVICE_ROLE_KEY",
  );
  if (!supabaseUrl || !publishableKey || !serviceRoleKey) {
    return json({ error: "Konfigurasi server belum lengkap" }, 500);
  }

  const userClient = createClient(supabaseUrl, publishableKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser();
  const user = userData?.user;
  if (userError || !user) {
    return json({ error: "Sesi tidak valid" }, 401);
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let notificationId: string | undefined;
  try {
    const { data: claim, error: claimError } = await admin
      .from("claims")
      .select("id, report_id, user_id")
      .eq("id", claimId)
      .eq("report_id", reportId)
      .eq("user_id", user.id)
      .maybeSingle();
    if (claimError) throw claimError;
    if (!claim) return json({ error: "Klaim tidak ditemukan" }, 403);

    const { data: report, error: reportError } = await admin
      .from("reports")
      .select("id, user_id, title")
      .eq("id", reportId)
      .maybeSingle();
    if (reportError) throw reportError;
    if (!report?.user_id || report.user_id === user.id) {
      return json({ sent: 0 });
    }

    const { data: notification, error: notificationError } = await admin
      .from("notifications")
      .select("id, title, body")
      .eq("report_id", reportId)
      .eq("actor_id", user.id)
      .eq("type", "claim")
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();
    if (notificationError) throw notificationError;
    if (!notification) return json({ error: "Notifikasi belum dibuat" }, 409);
    notificationId = notification.id;

    const { error: deliveryError } = await admin
      .from("push_deliveries")
      .insert({ notification_id: notification.id });
    if (deliveryError) {
      if (deliveryError.code === "23505") {
        return json({ sent: 0, duplicate: true });
      }
      throw deliveryError;
    }

    const { data: devices, error: devicesError } = await admin
      .from("push_devices")
      .select("id, token")
      .eq("user_id", report.user_id)
      .eq("platform", "android")
      .limit(20);
    if (devicesError) throw devicesError;
    if (!devices?.length) return json({ sent: 0 });

    const response = await firebaseMessaging().sendEachForMulticast({
      tokens: devices.map((device) => device.token),
      notification: { title: notification.title, body: notification.body },
      data: {
        type: "claim",
        report_id: reportId,
        notification_id: notification.id,
      },
      android: {
        priority: "high",
        ttl: 3600 * 1000,
        restrictedPackageName: "com.hidayat.temubarang",
        notification: {
          channelId: "claim_notifications",
          icon: "ic_stat_temubarang",
          color: "#789681",
          sound: "default",
          defaultVibrateTimings: true,
          visibility: "private",
        },
      },
    });

    const invalidDeviceIds = response.responses.flatMap((result, index) => {
      const code = result.error?.code;
      const invalid =
        code === "messaging/registration-token-not-registered" ||
        code === "messaging/invalid-registration-token";
      return !result.success && invalid ? [devices[index].id] : [];
    });
    if (invalidDeviceIds.length) {
      const { error: cleanupError } = await admin
        .from("push_devices")
        .delete()
        .in("id", invalidDeviceIds);
      if (cleanupError) console.error("Gagal membersihkan token", cleanupError.message);
    }

    const errors = response.responses
      .filter((result) => !result.success)
      .map((result) => `${result.error?.code}: ${result.error?.message}`);
    return json({ sent: response.successCount, failed: response.failureCount, errors });
  } catch (error) {
    if (notificationId) {
      await admin
        .from("push_deliveries")
        .delete()
        .eq("notification_id", notificationId);
    }
    const message = error instanceof Error ? error.message : String(error);
    console.error("Gagal mengirim push", message);
    return json({ error: "Gagal mengirim notifikasi", detail: message }, 502);
  }
});
