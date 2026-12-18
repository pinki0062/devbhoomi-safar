export function normalizePhone(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const digits = value.replace(/\D/g, "");
  const ten = digits.slice(-10);
  return /^[6-9]\d{9}$/.test(ten) ? ten : null;
}

export function isValidRequestId(value: unknown): value is string {
  return typeof value === "string" && /^[A-Za-z0-9_-]{1,200}$/.test(value);
}

export function parseAllowedOrigins(value: string | null | undefined): string[] {
  return (value ?? "").split(",").map((item) => item.trim()).filter(Boolean);
}

// Requests without Origin are expected from native mobile clients.
// Origin is a browser isolation control, not caller authentication.
export function isAllowedOrigin(origin: string | null, allowed: string[]): boolean {
  return origin === null || allowed.includes(origin);
}

export function isExpired(expiresAt: string | number | Date, now = Date.now()): boolean {
  const timestamp = expiresAt instanceof Date
    ? expiresAt.getTime()
    : typeof expiresAt === "number"
    ? expiresAt
    : Date.parse(expiresAt);
  return !Number.isFinite(timestamp) || timestamp <= now;
}

export function isProviderObject(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

export async function readProviderJson(response: Response, maxBytes = 16_384): Promise<Record<string, unknown>> {
  if (!response.body) {
    throw Object.assign(new Error("NaCaller returned an empty response."), { status: 502 });
  }
  const reader = response.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > maxBytes) {
        await reader.cancel();
        throw Object.assign(new Error("NaCaller response exceeded the allowed size."), { status: 502 });
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  const bytes = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.length;
  }
  let parsed: unknown;
  try {
    parsed = JSON.parse(new TextDecoder().decode(bytes));
  } catch {
    throw Object.assign(new Error("NaCaller returned an invalid response."), { status: 502 });
  }
  if (!isProviderObject(parsed)) {
    throw Object.assign(new Error("NaCaller returned an invalid response."), { status: 502 });
  }
  return parsed;
}


export function isValidConsumeCandidate(
  row: unknown,
  phone: string,
  now = Date.now(),
): boolean {
  if (!isProviderObject(row)) return false;
  if (row.phone !== phone || row.used_at !== null || row.status === "expired") return false;
  if (typeof row.expires_at !== "string" && typeof row.expires_at !== "number" && !(row.expires_at instanceof Date)) return false;
  if (isExpired(row.expires_at, now)) return false;
  if (row.method === "missed_call") return true;
  return row.method === "voice" && row.status === "verified";
}


export async function fetchWithTimeout(
  input: RequestInfo | URL,
  init: RequestInit = {},
  timeoutMs = 8_000,
  fetcher: typeof fetch = fetch,
): Promise<Response> {
  try {
    return await fetcher(input, {
      ...init,
      signal: AbortSignal.timeout(timeoutMs),
    });
  } catch {
    throw Object.assign(new Error("NaCaller provider is temporarily unavailable."), { status: 503 });
  }
}


export function getStatusRequestId(
  method: string,
  url: URL,
  body: unknown,
): unknown {
  if (method === "GET") return url.searchParams.get("requestId");
  if (method !== "POST" || !isProviderObject(body)) return null;
  return body.requestId;
}

/**
 * Reads a small client request body without trusting Content-Length.
 * The byte limit is enforced while streaming, before JSON parsing.
 */
export async function readRequestJson(
  request: Request,
  maxBytes = 8_192,
): Promise<Record<string, unknown>> {
  const declaredLength = request.headers.get("content-length");
  if (declaredLength && /^\d+$/.test(declaredLength) && Number(declaredLength) > maxBytes) {
    throw Object.assign(new Error("Request body is too large."), { status: 413 });
  }
  if (!request.body) return {};
  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > maxBytes) {
        await reader.cancel();
        throw Object.assign(new Error("Request body is too large."), { status: 413 });
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  if (total === 0) return {};
  const bytes = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.byteLength;
  }
  let parsed: unknown;
  try {
    parsed = JSON.parse(new TextDecoder().decode(bytes));
  } catch {
    throw Object.assign(new Error("Request body must be valid JSON."), { status: 400 });
  }
  if (!isProviderObject(parsed)) {
    throw Object.assign(new Error("Request body must be a JSON object."), { status: 400 });
  }
  return parsed;
}
