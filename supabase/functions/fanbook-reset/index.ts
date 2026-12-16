// 리센느 팬노트: 비밀번호 찾기 메일 요청 창구 (2026-12-16)
// 앱은 /auth/v1/recover 대신 이 함수를 부른다. 요청마다 reset_request_log 에 IP·이메일 해시를 남기고,
// 같은 IP 1시간 5번 / 하루 서로 다른 이메일 3개 / 같은 이메일 1시간 3번을 넘으면 429 로 막는다.
// 응답은 ok 또는 rate_limited 뿐 — 가입 여부는 알려 주지 않는다.
// 배포: 함수 이름 fanbook-reset, Verify JWT 끔 (로그인 전 화면)
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "authorization, apikey, content-type, x-client-info",
  "access-control-allow-methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "content-type": "application/json" } });

async function sha256(s: string) {
  const b = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return Array.from(new Uint8Array(b)).map((x) => x.toString(16).padStart(2, "0")).join("");
}
function clientIp(req: Request): string | null {
  const h = req.headers;
  const v = h.get("cf-connecting-ip") ?? h.get("x-real-ip") ?? h.get("x-forwarded-for")?.split(",")[0]?.trim() ?? null;
  return v && v.length > 0 ? v : null;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: cors });
  if (req.method !== "POST") return json({ error: "method" }, 405);
  let email = "";
  try { email = String((await req.json())?.email ?? "").trim().toLowerCase(); } catch { /* 빈 몸 */ }
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email) || email.length > 254) return json({ error: "bad_email" }, 400);

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });
  const ip = clientIp(req);
  const hash = await sha256(email);
  const hour = new Date(Date.now() - 3600e3).toISOString();
  const day = new Date(Date.now() - 86400e3).toISOString();
  let reason: string | null = null;
  try {
    if (ip) {
      const { data } = await admin.from("reset_request_log").select("email_hash, created_at")
        .eq("app", "fanbook").eq("ip", ip).eq("blocked", false).gte("created_at", day).limit(300);
      const rows = (data ?? []) as { email_hash: string; created_at: string }[];
      const keys = new Set(rows.map((r) => r.email_hash)); keys.add(hash);
      if (rows.filter((r) => r.created_at >= hour).length >= 5) reason = "ip_hourly";
      else if (keys.size > 3) reason = "ip_many_emails";
    }
    if (!reason) {
      const { count } = await admin.from("reset_request_log").select("id", { count: "exact", head: true })
        .eq("app", "fanbook").eq("email_hash", hash).eq("blocked", false).gte("created_at", hour);
      if ((count ?? 0) >= 3) reason = "email_hourly";
    }
  } catch (e) { console.error("fanbook-reset 한도 확인 실패", e); }

  await admin.from("reset_request_log").insert({
    app: "fanbook", ip, email_hash: hash, blocked: !!reason, reason,
    user_agent: (req.headers.get("user-agent") ?? "").slice(0, 200),
  });
  if (reason) return json({ error: "rate_limited" }, 429);

  const { error } = await admin.auth.resetPasswordForEmail(email);
  if (error) {
    console.error("fanbook-reset 메일", error.message);
    if (/rate|security purposes|seconds/i.test(error.message)) return json({ error: "rate_limited" }, 429);
  }
  return json({ ok: true });
});
