import { assertEquals, assertMatch, assertNotEquals } from "jsr:@std/assert";
import { generateTransactionOtp, hashTransactionOtp } from "./otp.ts";

Deno.test("transaction OTP generator returns six decimal digits", () => {
  for (let i = 0; i < 100; i++) {
    assertMatch(generateTransactionOtp(), /^\d{6}$/);
  }
});

Deno.test("transaction OTP hashes are scoped to booking and purpose", async () => {
  const first = await hashTransactionOtp("booking-1:pickup", "123456");
  const same = await hashTransactionOtp("booking-1:pickup", "123456");
  const otherPurpose = await hashTransactionOtp("booking-1:delivery", "123456");
  const otherBooking = await hashTransactionOtp("booking-2:pickup", "123456");
  assertEquals(first, same);
  assertNotEquals(first, otherPurpose);
  assertNotEquals(first, otherBooking);
  assertMatch(first, /^[a-f0-9]{64}$/);
});
