import fs from "node:fs";
import assert from "node:assert/strict";

const files = [
  "supabase/functions/parcel-otp/index.ts",
  "supabase/functions/taxi-ride-otp/index.ts",
  "supabase/functions/hotel-checkin-otp/index.ts",
];

for (const path of files) {
  const source = fs.readFileSync(path, "utf8");
  assert.ok(source.includes('../_shared/otp.ts'), path + " must use shared OTP primitives");
  assert.ok(source.includes("generateTransactionOtp()"), path + " must use shared secure generator");
  assert.ok(source.includes("hashTransactionOtp("), path + " must use scoped OTP hashing");
  assert.ok(!source.includes("function makeOtp("), path + " must not define a separate generator");
  assert.ok(!source.includes("function hash("), path + " must not define a separate hash helper");
}

const parcel = fs.readFileSync(files[0], "utf8");
assert.ok(!parcel.includes("TWILIO_") && !parcel.includes("api.twilio.com"), "Parcel OTP must remain in-app with no SMS provider");

console.log("Taxi, Hotel and Parcel share the same server-side transaction OTP primitives.");
