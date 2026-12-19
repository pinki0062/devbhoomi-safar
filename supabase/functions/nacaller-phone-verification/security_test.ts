import {
  isAllowedOrigin,
  isValidConsumeCandidate,
  isExpired,
  isProviderObject,
  isValidRequestId,
  normalizePhone,
  readProviderJson,
  parseAllowedOrigins,
  fetchWithTimeout,
  getStatusRequestId,
  readRequestJson,
} from "./security.ts";

function assert(condition: unknown, message: string): asserts condition {
  if (!condition) throw new Error(message);
}

Deno.test("normalizes valid Indian mobile numbers", () => {
  assert(normalizePhone("9876543210") === "9876543210", "10-digit number");
  assert(normalizePhone("+91 98765-43210") === "9876543210", "country prefix and separators");
});
Deno.test("rejects invalid mobile numbers", () => {
  for (const value of ["1234567890", "5876543210", "987654321", "", null, 9876543210]) {
    assert(normalizePhone(value) === null, `must reject ${String(value)}`);
  }
});
Deno.test("accepts bounded safe request IDs", () => {
  assert(isValidRequestId("abc_123-XYZ"), "safe id");
  assert(isValidRequestId("a".repeat(200)), "200 characters");
});
Deno.test("rejects malformed or oversized request IDs", () => {
  for (const value of ["", "a".repeat(201), "bad/id", "space id", null, 123]) {
    assert(!isValidRequestId(value), `must reject ${String(value)}`);
  }
});
Deno.test("parses origin allowlist with whitespace and empty entries", () => {
  const origins = parseAllowedOrigins(" https://app.example, ,https://admin.example ");
  assert(origins.length === 2, "only two non-empty origins");
  assert(origins[0] === "https://app.example", "first origin trimmed");
});
Deno.test("allows native requests without Origin but rejects unknown browser origins", () => {
  const allowed = ["https://app.example"];
  assert(isAllowedOrigin(null, allowed), "native no-Origin request");
  assert(isAllowedOrigin("https://app.example", allowed), "configured browser origin");
  assert(!isAllowedOrigin("https://evil.example", allowed), "unlisted browser origin");
});
Deno.test("treats expiry boundary and invalid timestamps as expired", () => {
  const now = 1_800_000_000_000;
  assert(isExpired(now - 1, now), "past expiry");
  assert(isExpired(now, now), "exact expiry boundary");
  assert(!isExpired(now + 1, now), "future expiry");
  assert(isExpired("not-a-date", now), "invalid expiry fails closed");
});
Deno.test("provider payload must be a non-null non-array object", () => {
  assert(isProviderObject({ verified: true }), "plain object");
  for (const value of [null, [], "{}", 1, true]) {
    assert(!isProviderObject(value), `must reject ${String(value)}`);
  }
});

Deno.test("parses a valid bounded provider JSON response", async () => {
  const data = await readProviderJson(new Response(JSON.stringify({ verified: true, phone: "9876543210" })));
  assert(data.verified === true, "verified flag preserved");
});
Deno.test("rejects malformed provider JSON with a safe status", async () => {
  let caught = false;
  try {
    await readProviderJson(new Response("{not-json"));
  } catch (error) {
    caught = (error as { status?: number }).status === 502;
  }
  assert(caught, "malformed JSON rejected as 502");
});
Deno.test("rejects oversized provider response before parsing", async () => {
  let caught = false;
  try {
    await readProviderJson(new Response("x".repeat(1025)), 1024);
  } catch (error) {
    caught = (error as { status?: number }).status === 502;
  }
  assert(caught, "oversized body rejected as 502");
});
Deno.test("rejects provider arrays and primitive JSON values", async () => {
  for (const payload of ["[]", "null", "42", '"text"']) {
    let caught = false;
    try {
      await readProviderJson(new Response(payload));
    } catch (error) {
      caught = (error as { status?: number }).status === 502;
    }
    assert(caught, `must reject ${payload}`);
  }
});
Deno.test("rejects empty provider response bodies", async () => {
  let caught = false;
  try {
    await readProviderJson(new Response(null));
  } catch (error) {
    caught = (error as { status?: number }).status === 502;
  }
  assert(caught, "empty response rejected as 502");
});


Deno.test("consume candidate rejects phone mismatch, replay, expiry, and every non-missed-call method", () => {
  const now = 1_800_000_000_000;
  const base = {
    phone: "9876543210",
    method: "missed_call",
    status: "pending",
    used_at: null,
    expires_at: new Date(now + 60_000).toISOString(),
  };
  assert(isValidConsumeCandidate(base, "9876543210", now), "valid pending missed-call candidate");
  assert(!isValidConsumeCandidate(base, "9123456789", now), "phone mismatch");
  assert(!isValidConsumeCandidate({ ...base, used_at: new Date(now).toISOString() }, base.phone, now), "replayed challenge");
  assert(!isValidConsumeCandidate({ ...base, expires_at: new Date(now).toISOString() }, base.phone, now), "expired boundary");
  assert(!isValidConsumeCandidate({ ...base, method: "voice", status: "pending" }, base.phone, now), "pending voice challenge rejected");
  assert(!isValidConsumeCandidate({ ...base, method: "voice", status: "verified" }, base.phone, now), "verified voice challenge also rejected");
  assert(!isValidConsumeCandidate({ ...base, method: "unknown" }, base.phone, now), "unknown method");
});


Deno.test("provider fetch attaches an abort timeout and preserves request options", async () => {
  const observedSignals: AbortSignal[] = [];
  const response = await fetchWithTimeout(
    "https://provider.invalid/test",
    { method: "POST", headers: { "x-test": "yes" } },
    1_000,
    async (_input, init) => {
      if (init?.signal) observedSignals.push(init.signal as AbortSignal);
      assert(init?.method === "POST", "method preserved");
      assert((init?.headers as Record<string, string>)["x-test"] === "yes", "headers preserved");
      return new Response(JSON.stringify({ ok: true }));
    },
  );
  assert(response.ok, "mock response returned");
  assert(observedSignals.length === 1 && observedSignals[0] instanceof AbortSignal, "an abort signal is attached");
});

Deno.test("provider fetch converts an abort timeout into a safe 503", async () => {
  let caught = false;
  try {
    await fetchWithTimeout(
      "https://provider.invalid/slow",
      {},
      5,
      (_input, init) => new Promise((_resolve, reject) => {
        const signal = init?.signal as AbortSignal;
        if (signal.aborted) reject(new DOMException("Aborted", "AbortError"));
        else signal.addEventListener("abort", () => reject(new DOMException("Aborted", "AbortError")), { once: true });
      }),
    );
  } catch (error) {
    caught = (error as { status?: number }).status === 503 &&
      (error as Error).message === "NaCaller provider is temporarily unavailable.";
  }
  assert(caught, "timeout must fail closed with a generic 503");
});


Deno.test("status action accepts requestId from GET query and POST JSON only", () => {
  const url = new URL("https://edge.example/status?requestId=get_123");
  assert(getStatusRequestId("GET", url, {}) === "get_123", "GET query requestId");
  assert(getStatusRequestId("POST", new URL("https://edge.example/status"), { requestId: "post_456" }) === "post_456", "POST body requestId");
  assert(getStatusRequestId("POST", url, {}) === undefined, "POST does not trust query parameter");
  assert(getStatusRequestId("GET", new URL("https://edge.example/status"), { requestId: "body_123" }) === null, "GET does not trust body");
  assert(getStatusRequestId("PUT", url, { requestId: "put_123" }) === null, "unsupported method");
  assert(getStatusRequestId("POST", url, null) === null, "non-object body");
});


Deno.test("reads a bounded JSON request object", async () => {
  const body = await readRequestJson(new Request("https://edge.example", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ action: "start", phone: "9876543210" }),
  }));
  assert(body.action === "start", "action parsed");
  assert(body.phone === "9876543210", "phone parsed");
});

Deno.test("rejects a request body exceeding the byte limit", async () => {
  let caught = false;
  try {
    await readRequestJson(new Request("https://edge.example", {
      method: "POST",
      body: JSON.stringify({ data: "x".repeat(2_000) }),
    }), 1_024);
  } catch (error) {
    caught = (error as { status?: number }).status === 413;
  }
  assert(caught, "oversized body rejected with 413");
});

Deno.test("rejects oversized declared content length before reading", async () => {
  let caught = false;
  try {
    await readRequestJson(new Request("https://edge.example", {
      method: "POST",
      headers: { "content-length": "2048" },
      body: "{}",
    }), 1_024);
  } catch (error) {
    caught = (error as { status?: number }).status === 413;
  }
  assert(caught, "declared oversize rejected");
});

Deno.test("rejects malformed and non-object request JSON", async () => {
  for (const payload of ["{bad", "[]", "null", "42", '"text"']) {
    let caught = false;
    try {
      await readRequestJson(new Request("https://edge.example", { method: "POST", body: payload }));
    } catch (error) {
      caught = (error as { status?: number }).status === 400;
    }
    assert(caught, `invalid request rejected: ${payload}`);
  }
});
