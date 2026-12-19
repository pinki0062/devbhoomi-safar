import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const functionSource = await readFile(
  new URL("../supabase/functions/nacaller-phone-verification/index.ts", import.meta.url),
  "utf8",
);
const security = await readFile(
  new URL("../supabase/functions/nacaller-phone-verification/security.ts", import.meta.url),
  "utf8",
);
const migration = await readFile(
  new URL("../supabase/migrations/20261218000100_nacaller_atomic_consume.sql", import.meta.url),
  "utf8",
);
const sessionMigration = await readFile(
  new URL("../supabase/migrations/20261218140000_nacaller_auth_session_lookup.sql", import.meta.url),
  "utf8",
);
const ipLimitMigration = await readFile(
  new URL("../supabase/migrations/20261218150000_nacaller_ip_rate_limit.sql", import.meta.url),
  "utf8",
);
const backend = await readFile(new URL("../src/services/backend.js", import.meta.url), "utf8");
const app = await readFile(new URL("../App.js", import.meta.url), "utf8");

const checks = [
  ["provider timeout is bounded", /AbortSignal\.timeout\(timeoutMs\)/.test(security) && /fetchWithTimeout\(BASE/.test(functionSource)],
  ["caller JSON body is byte-capped before parsing", /readRequestJson\(req, 8_192\)/.test(functionSource) && /total > maxBytes/.test(security)],
  ["unsupported HTTP methods are rejected", /req\.method !== "GET" && req\.method !== "POST"/.test(functionSource)],
  ["provider response is byte-capped", /total > maxBytes/.test(security) && /readProviderJson\(response\)/.test(functionSource)],
  ["provider JSON must be an object", /if \(!isProviderObject\(parsed\)\)/.test(security) && /readProviderJson\(response\)/.test(functionSource)],
  ["wildcard CORS is absent", !/Access-Control-Allow-Origin["']?\s*:\s*["']\*["']/.test(functionSource)],
  ["browser origin allowlist is required", /NACALLER_ALLOWED_ORIGINS/.test(functionSource)],
  ["unknown browser origins are rejected", /!isAllowedOrigin\(origin, allowlist\)/.test(functionSource) && /export function isAllowedOrigin/.test(security)],
  ["native no-Origin requests are deliberately handled", /Native app requests normally have no Origin header/.test(functionSource)],
  ["POST status uses JSON requestId", /getStatusRequestId\(req\.method, url, body\)/.test(functionSource) && /method !== "POST"/.test(security)],
  ["request IDs are format and length checked", /\^\[A-Za-z0-9_-\]\{1,200\}\$/.test(security)],
  ["provider request IDs are validated before storage", security.includes("export function isValidRequestId") && functionSource.includes("isValidRequestId(requestId)")],
  ["missed-call status request IDs are validated", functionSource.includes("isValidRequestId(requestId)")],
  ["consume uses atomic RPC", /db\.rpc\("nacaller_consume_verification"/.test(functionSource)],
  ["raw exception message is not logged", !/console\.error\([^\n]*\.message/.test(functionSource)],
  ["SQL consume function locks challenge row", /for update/i.test(migration)],
  ["SQL consume function rejects used and expired rows", /v_row\.used_at is not null/i.test(migration) && /v_row\.expires_at <= now\(\)/i.test(migration)],
  ["SQL execute privilege is limited to service_role", /revoke all on function public\.nacaller_consume_verification[\s\S]*from public, anon, authenticated/i.test(migration) && /grant execute[\s\S]*to service_role/i.test(migration)],
  ["existing SMS login request remains intact", /supabase\.auth\.signInWithOtp\(\{ phone \}\)/.test(backend)],
  ["existing SMS login verification remains intact", /supabase\.auth\.verifyOtp\(\{ phone, token, type: 'sms' \}\)/.test(backend)],
  ["NaCaller consumes the verified challenge before session issuance", functionSource.indexOf('db.rpc("nacaller_consume_verification"') < functionSource.indexOf("issueVerifiedPhoneLoginLink(db, phone)")],
  ["session bridge uses Supabase one-time magic link", functionSource.includes('type: "magiclink"') && functionSource.includes("auth.admin.generateLink")],
  ["session bridge returns only the hashed one-time token", functionSource.includes("token_hash: tokenHash") && !functionSource.includes("access_token") && !functionSource.includes("refresh_token")],
  ["Admin accounts are excluded from phone onboarding", functionSource.includes("account.is_admin") && sessionMigration.includes("aa.active = true")],
  ["phone lookup is restricted to service_role", /revoke all on function public\.nacaller_lookup_auth_user[\s\S]*from public, anon, authenticated/i.test(sessionMigration) && /grant execute[\s\S]*to service_role/i.test(sessionMigration)],
  ["ambiguous phone-to-account matches are rejected", functionSource.includes("rows.length > 1")],

  ["NaCaller start requests missed-call verification without voice method", /if \(action === "start"\)[\s\S]*?api\("\/start", "POST", \{ phone, reference: phone \}\)/.test(functionSource) && !functionSource.includes('method: "voice"')],
  ["NaCaller challenge is stored as missed_call", /request_id: requestId, phone, method: "missed_call"/.test(functionSource)],
  ["NaCaller start requires provider missed-call number", functionSource.includes('typeof data.callNumber !== "string"') && functionSource.includes("data.callNumber.trim()")],
  ["NaCaller consume confirms provider phone and verified status", /saved.method === "missed_call"[\s\S]*?upstream.verified !== true \|\| upstream.phone !== phone/.test(functionSource)],
  ["mobile app starts and verifies missed-call flow only", app.includes("startNaCallerMissedCall") && app.includes("verifyNaCallerMissedCall") && !app.includes("startNaCallerVoice") && !app.includes("Voice Call OTP")],
  ["SMS OTP remains available as backup", app.includes("SMS OTP Backup विकल्प") && backend.includes("supabase.auth.signInWithOtp({ phone })")],
  ["mobile app completes a real Supabase magic-link session", backend.includes("verifyOtp({ token_hash: tokenHash, type: 'magiclink' })")],
  ["NaCaller login preserves existing profile fields", backend.includes("ensureNaCallerProfile") && app.includes("ensureNaCallerProfile(phone, lang)")],
  ["SMS OTP request and verification helpers remain implemented", backend.includes("supabase.auth.signInWithOtp({ phone })") && backend.includes("supabase.auth.verifyOtp({ phone, token, type: 'sms' })")],
  ["SMS OTP backup is visible on the mobile login screen", app.includes("SMS OTP Backup विकल्प") && app.includes("SMS OTP भेजें")],
  ["SMS OTP backup input strips non-digits correctly", app.includes("replace(/\\D/g,'').slice(0,6)") && app.includes("SMS में आया 6 अंकों का OTP")],
  ["successful SMS login continues directly to the selected Driver panel", /if \(role === 'driver'\)[\s\S]*?await openPartnerPanel\('driver'\)/.test(app)],
  ["Driver login prompt explicitly offers Missed Call and SMS backup", app.includes("Missed Call Verification या SMS OTP Backup") && app.includes("Missed Call Verification or the SMS OTP Backup")],
  ["Driver registration form is role-specific and collects only the driver name first", app.includes("page === 'register' && role === 'driver'") && app.includes("fields = ['name']")],
  ["Driver registration creates the authenticated user's driver profile", app.includes("registerMyDriverProfile({ serviceAreas: [] })") && app.includes("upsertMyProfile({ full_name: form.name.trim(), preferred_language: lang })")],
  ["Driver registration continues to vehicle onboarding after profile creation", /registerMyDriverProfile\(\{ serviceAreas: \[\] \}\)[\s\S]*?go\('addVehicle'\)/.test(app)],
  ["Hotel Owner registration has its own form and required category", app.includes("page === 'register' && role === 'hotel'") && app.includes("fields = ['name', 'owner_name', 'owner_phone'") && app.includes("if (!form.hotel_category)")],
  ["Hotel Owner registration enforces the OTP-verified phone number", app.includes("const verifiedOwnerPhone = String(sessionUser?.phone || '')") && app.includes("does not match") === false && app.includes("!== verifiedOwnerPhone")],
  ["partner declaration maps Driver and Hotel Owner to distinct roles", app.includes("if (declarationRole === 'driver') setRole('driver')") && app.includes("if (declarationRole === 'hotel_owner') setRole('hotel')")],

  ["NaCaller start uses the versioned phone/IP limiter", functionSource.includes('nacaller_allow_start_v2') && functionSource.includes('getClientIpHash(req)')],
  ["client IP is stored only as a keyed HMAC", functionSource.includes('cf-connecting-ip') && functionSource.includes('name: "HMAC"') && ipLimitMigration.includes('ip_hash text') && !ipLimitMigration.includes('client_ip text')],
  ["IP rate limit trusts only the platform client-IP header", functionSource.includes('cf-connecting-ip') && !functionSource.includes('x-forwarded-for')],
  ["IP rate limit is bounded to 10 starts per 15 minutes", /v_ip_count >= 10/.test(ipLimitMigration) && /interval '15 minutes'/.test(ipLimitMigration)],
  ["phone rate limit remains 3 starts per 15 minutes", /v_phone_count >= 3/.test(ipLimitMigration) && /interval '15 minutes'/.test(ipLimitMigration)],
  ["IP rate-limit table is server-only", /revoke all on table public\.nacaller_start_ip_limits[\s\S]*from public, anon, authenticated/i.test(ipLimitMigration)],
  ["status checks have a per-challenge rate limit", functionSource.includes('p_action: "status"') && /v_limit := 12/.test(migration) && /interval '5 minutes'/.test(migration)],
  ["consume attempts have a per-challenge rate limit", functionSource.includes('p_action: "consume"') && /v_limit := 5/.test(migration) && /interval '15 minutes'/.test(migration)],
  ["request action rate-limit RPC is service-role only", /revoke all on function public\.nacaller_allow_request_action[\s\S]*from public, anon, authenticated/i.test(migration) && /grant execute[\s\S]*to service_role/i.test(migration)],
  ["NaCaller helper rejects every non-missed-call method", /return row\.method === "missed_call"/.test(await readFile(new URL("../supabase/functions/nacaller-phone-verification/security.ts", import.meta.url), "utf8"))],
  ["atomic consume rejects every non-missed-call challenge", /v_row\.method <> 'missed_call'/.test(migration)],


];

let failed = 0;
for (const [name, passed] of checks) {
  console.log(`${passed ? "PASS" : "FAIL"} - ${name}`);
  if (!passed) failed++;
}
console.log(`\n${checks.length - failed}/${checks.length} source-contract checks passed.`);
if (failed) process.exitCode = 1;
