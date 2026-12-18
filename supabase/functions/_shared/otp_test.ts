import { assertEquals, assertMatch, assertNotEquals } from "jsr:@std/assert";
import { generateTransactionOtp, hashTransactionOtp } from "./otp.ts";

const TEST_SECRET = "test-only-secret-with-at-least-32-characters";

Deno.test("transaction OTP generator returns six decimal digits", () => {
  for (let i = 0; i < 100; i++) {
    assertMatch(generateTransactionOtp(), /^\d{6}$/);
  }
});

Deno.test("transaction OTP HMACs are scoped to booking, purpose, and secret", async () => {
  const first = await hashTransactionOtp("booking-1:pickup", "123456", TEST_SECRET);
  const same = await hashTransactionOtp("booking-1:pickup", "123456", TEST_SECRET);
  const otherPurpose = await hashTransactionOtp("booking-1:delivery", "123456", TEST_SECRET);
  const otherBooking = await hashTransactionOtp("booking-2:pickup", "123456", TEST_SECRET);
  const otherSecret = await hashTransactionOtp("booking-1:pickup", "123456", "different-test-secret-with-32-chars");
  assertEquals(first, same);
  assertNotEquals(first, otherPurpose);
  assertNotEquals(first, otherBooking);
  assertNotEquals(first, otherSecret);
  assertMatch(first, /^[a-f0-9]{64}$/);
});
