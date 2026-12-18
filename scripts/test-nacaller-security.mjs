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
const backend = await readFile(new URL("../src/services/backend.js", import.meta.url), "utf8");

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
  ["voice check request IDs are validated", functionSource.includes("isValidRequestId(id)")],
  ["consume uses atomic RPC", /db\.rpc\("nacaller_consume_verification"/.test(functionSource)],
  ["raw exception message is not logged", !/console\.error\([^\n]*\.message/.test(functionSource)],
  ["SQL consume function locks challenge row", /for update/i.test(migration)],
  ["SQL consume function rejects used and expired rows", /v_row\.used_at is not null/i.test(migration) && /v_row\.expires_at <= now\(\)/i.test(migration)],
  ["SQL execute privilege is limited to service_role", /revoke all on function public\.nacaller_consume_verification[\s\S]*from public, anon, authenticated/i.test(migration) && /grant execute[\s\S]*to service_role/i.test(migration)],
  ["existing SMS login request remains intact", /supabase\.auth\.signInWithOtp\(\{ phone \}\)/.test(backend)],
  ["existing SMS login verification remains intact", /supabase\.auth\.verifyOtp\(\{ phone, token, type: 'sms' \}\)/.test(backend)],
];

let failed = 0;
for (const [name, passed] of checks) {
  console.log(`${passed ? "PASS" : "FAIL"} - ${name}`);
  if (!passed) failed++;
}
console.log(`\n${checks.length - failed}/${checks.length} source-contract checks passed.`);
if (failed) process.exitCode = 1;
