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

export async function hashTransactionOtp(scope: string, otp: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(`${scope}:${otp}`),
  );
  return Array.from(new Uint8Array(digest))
    .map((value) => value.toString(16).padStart(2, "0"))
    .join("");
}
