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
