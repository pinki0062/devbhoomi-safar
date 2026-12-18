// Shared server-side OTP primitives for all Devbhoomi Safar transaction flows.
// Never import this module into the customer app bundle.
export function generateTransactionOtp(): string {
  const range = 0x1_0000_0000;
  const ceiling = Math.floor(range / 1_000_000) * 1_000_000;
  const sample = new Uint32Array(1);
  let value = 0;
  do {
    crypto.getRandomValues(sample);
    value = sample[0];
  } while (value >= ceiling);
  return String(value % 1_000_000).padStart(6, "0");
}

// HMAC prevents a database-only leak from enabling an offline brute-force
// of the six-digit OTP space. The secret is supplied only by Edge Functions.
export async function hashTransactionOtp(scope: string, otp: string, secret: string): Promise<string> {
  if (!secret || secret.length < 32) throw new Error("OTP hash secret is not configured securely.");
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const digest = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(`${scope}:${otp}`),
  );
  return Array.from(new Uint8Array(digest))
    .map((value) => value.toString(16).padStart(2, "0"))
    .join("");
}
