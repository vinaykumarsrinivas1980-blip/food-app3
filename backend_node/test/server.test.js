// @ts-check
import assert from "node:assert/strict";
import fs from "node:fs";
import http from "node:http";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import { createApp } from "../server.js";

/**
 * @param {{
 *   env?: Record<string, string | undefined>;
 *   fetchImpl?: typeof fetch;
 *   maxUploadBytes?: number;
 * }} [options]
 */
async function startTestServer(options = {}) {
  const uploadDir = fs.mkdtempSync(path.join(os.tmpdir(), "health-uploads-"));
  const app = createApp({
    uploadDir,
    env: { LOG_LEVEL: "silent", ...options.env },
    fetchImpl: options.fetchImpl,
    maxUploadBytes: options.maxUploadBytes,
  });
  const server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", () => resolve(undefined)));
  const address = server.address();
  if (!address || typeof address === "string") {
    throw new Error("Expected numeric server port");
  }
  const { port } = address;
  const baseUrl = `http://127.0.0.1:${port}`;
  return {
    baseUrl,
    uploadDir,
    async close() {
      await new Promise((resolve) => server.close(resolve));
      fs.rmSync(uploadDir, { recursive: true, force: true });
    },
  };
}

test("GET /, /health, and /metrics report service health, security headers, and telemetry", async () => {
  const srv = await startTestServer({
    env: { ROBOFLOW_API_KEY: "rf_test_key" },
  });
  try {
    const rootRes = await fetch(`${srv.baseUrl}/`);
    assert.equal(rootRes.status, 200);
    assert.equal(rootRes.headers.get("access-control-allow-origin"), "*");
    assert.equal(rootRes.headers.get("x-content-type-options"), "nosniff");
    const rootJson = await rootRes.json();
    assert.equal(rootJson.status, "healthy");
    assert.equal(rootJson.configured.roboflow, true);
    assert.equal(rootJson.configured.geminiFallback, false);

    const healthRes = await fetch(`${srv.baseUrl}/health`);
    assert.equal(healthRes.status, 200);

    const metricsRes = await fetch(`${srv.baseUrl}/metrics`);
    assert.equal(metricsRes.status, 200);
    const metrics = await metricsRes.json();
    assert.ok(metrics.requestsTotal >= 2);
    assert.equal(metrics.analyzeMealTotal, 0);
  } finally {
    await srv.close();
  }
});

test("POST /analyze-meal returns 500 when ROBOFLOW_API_KEY is missing", async () => {
  const srv = await startTestServer({ env: {} });
  try {
    const res = await fetch(`${srv.baseUrl}/analyze-meal`, { method: "POST" });
    assert.equal(res.status, 500);
    const body = await res.json();
    assert.equal(body.success, false);
    assert.match(body.error, /ROBOFLOW_API_KEY/);
  } finally {
    await srv.close();
  }
});

test("POST /analyze-meal returns 400 when no image is uploaded", async () => {
  const srv = await startTestServer({
    env: { ROBOFLOW_API_KEY: "rf_test_key" },
  });
  try {
    const res = await fetch(`${srv.baseUrl}/analyze-meal`, { method: "POST" });
    assert.equal(res.status, 400);
    const body = await res.json();
    assert.equal(body.success, false);
    assert.equal(body.error, "No image uploaded");
  } finally {
    await srv.close();
  }
});

test("POST /analyze-meal rejects unsupported MIME types via Zod validation", async () => {
  const srv = await startTestServer({
    env: { ROBOFLOW_API_KEY: "rf_test_key" },
  });
  try {
    const form = new FormData();
    form.append(
      "image",
      new Blob([Buffer.from("<script>alert(1)</script>")], { type: "text/html" }),
      "payload.html"
    );
    const res = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form,
    });
    assert.equal(res.status, 400);
    const body = await res.json();
    assert.equal(body.success, false);
    assert.match(body.error, /Unsupported image MIME type/);
    assert.equal(fs.readdirSync(srv.uploadDir).length, 0);
  } finally {
    await srv.close();
  }
});

test("POST /analyze-meal returns parsed nutrition items and cleans up temp upload", async () => {
  const srv = await startTestServer({
    env: { ROBOFLOW_API_KEY: "rf_test_key" },
    fetchImpl: async () =>
      new Response(
        JSON.stringify({
          outputs: [
            {
              is_food: true,
              scale_reference: "assumed_plate",
              items: [
                { name: "Masala Dosa", calories_kcal: 330, estimated_weight_g: 180 },
              ],
              meal_totals: { total_calories_kcal: 330 },
            },
          ],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      ),
  });

  try {
    const form = new FormData();
    form.append("image", new Blob([Buffer.from([1, 2, 3])], { type: "image/jpeg" }), "meal.jpg");

    const res = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form,
    });
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(body.success, true);
    assert.equal(body.items.length, 1);
    assert.equal(body.items[0].name, "Masala Dosa");
    assert.equal(fs.readdirSync(srv.uploadDir).length, 0);
  } finally {
    await srv.close();
  }
});

test("POST /analyze-meal handles non-food and malformed Roboflow payloads", async () => {
  let mode = "nonfood";
  const srv = await startTestServer({
    env: { ROBOFLOW_API_KEY: "rf_test_key" },
    fetchImpl: async () =>
      new Response(
        JSON.stringify({
          outputs: [
            mode === "nonfood"
              ? { is_food: false, items: [] }
              : { json_parse_error: true },
          ],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      ),
  });

  try {
    const form1 = new FormData();
    form1.append("image", new Blob([Buffer.from([1, 2])], { type: "image/png" }), "logo.png");
    const nonFoodRes = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form1,
    });
    assert.equal(nonFoodRes.status, 200);
    const nonFoodBody = await nonFoodRes.json();
    assert.equal(nonFoodBody.success, false);
    assert.equal(nonFoodBody.is_food, false);

    mode = "malformed";
    const form2 = new FormData();
    form2.append("image", new Blob([Buffer.from([1, 2])], { type: "image/png" }), "bad.png");
    const badRes = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form2,
    });
    assert.equal(badRes.status, 200);
    const badBody = await badRes.json();
    assert.equal(badBody.success, false);
    assert.match(badBody.error, /could not be parsed/);
  } finally {
    await srv.close();
  }
});

test("POST /analyze-meal falls back to Direct Gemini Vision when Roboflow errors", async () => {
  let callCount = 0;
  const srv = await startTestServer({
    env: {
      ROBOFLOW_API_KEY: "rf_test_key",
      GEMINI_API_KEY: "gemini_test_key",
      UPSTREAM_MAX_RETRIES: "0",
    },
    fetchImpl: async (url) => {
      callCount += 1;
      if (String(url).includes("detect.roboflow.com")) {
        return new Response(JSON.stringify({ error: { message: "upstream down" } }), {
          status: 502,
          headers: { "Content-Type": "application/json" },
        });
      }
      return new Response(
        JSON.stringify({
          candidates: [
            {
              content: {
                parts: [
                  {
                    text: JSON.stringify({
                      items: [{ name: "Idli", calories_kcal: 120 }],
                      meal_totals: { total_calories_kcal: 120 },
                    }),
                  },
                ],
              },
            },
          ],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
    },
  });

  try {
    const form = new FormData();
    form.append("image", new Blob([Buffer.from([4, 5, 6])], { type: "image/jpeg" }), "meal.jpg");
    const res = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form,
    });
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(callCount, 2);
    assert.equal(body.success, true);
    assert.equal(body.items[0].name, "Idli");

    const metricsRes = await fetch(`${srv.baseUrl}/metrics`);
    const metrics = await metricsRes.json();
    assert.equal(metrics.analyzeMealFallback, 1);
  } finally {
    await srv.close();
  }
});

test("POST /analyze-meal returns 413 when upload exceeds maxUploadBytes", async () => {
  const srv = await startTestServer({
    env: { ROBOFLOW_API_KEY: "rf_test_key" },
    maxUploadBytes: 16,
  });
  try {
    const form = new FormData();
    form.append(
      "image",
      new Blob([Buffer.alloc(64, 1)], { type: "image/jpeg" }),
      "large.jpg"
    );
    const res = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form,
    });
    assert.equal(res.status, 413);
    const body = await res.json();
    assert.equal(body.success, false);
    assert.match(body.error, /exceeds the maximum allowed size/);
  } finally {
    await srv.close();
  }
});

test("returns structured JSON for malformed JSON bodies and unknown routes", async () => {
  const srv = await startTestServer({ env: {} });
  try {
    const badJsonRes = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: "{bad-json",
    });
    assert.equal(badJsonRes.status, 400);
    const badJsonBody = await badJsonRes.json();
    assert.equal(badJsonBody.success, false);
    assert.equal(badJsonBody.error, "Invalid JSON request body.");

    const notFoundRes = await fetch(`${srv.baseUrl}/non-existent`);
    assert.equal(notFoundRes.status, 404);
    const notFoundBody = await notFoundRes.json();
    assert.equal(notFoundBody.success, false);
    assert.match(notFoundBody.error, /Route not found/);
  } finally {
    await srv.close();
  }
});

test("POST /analyze-meal enforces rate limits, CORS allowlist, query validation, and magic bytes", async () => {
  const srv = await startTestServer({
    env: {
      ROBOFLOW_API_KEY: "rf_test_key",
      CORS_ORIGINS: "https://app.example.test",
      RATE_LIMIT_MAX: "2",
      RATE_LIMIT_WINDOW_MS: "60000",
    },
    fetchImpl: async () =>
      new Response(
        JSON.stringify({
          outputs: [{ is_food: true, items: [{ name: "Poha", calories_kcal: 250 }] }],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      ),
  });

  try {
    const allowedOriginRes = await fetch(`${srv.baseUrl}/health`, {
      headers: { Origin: "https://app.example.test" },
    });
    assert.equal(
      allowedOriginRes.headers.get("access-control-allow-origin"),
      "https://app.example.test"
    );

    const blockedOriginRes = await fetch(`${srv.baseUrl}/health`, {
      headers: { Origin: "https://evil.example.test" },
    });
    assert.equal(blockedOriginRes.headers.get("access-control-allow-origin"), null);

    // Invalid query parameter rejected before upstream call
    const badQueryRes = await fetch(
      `${srv.baseUrl}/analyze-meal?confidence_threshold=2.5`,
      { method: "POST" }
    );
    assert.equal(badQueryRes.status, 400);

    // Reject octet-stream without valid image magic bytes
    const badOctetForm = new FormData();
    badOctetForm.append(
      "image",
      new Blob([Buffer.from("not-an-image-bytes")], { type: "application/octet-stream" }),
      "fake.bin"
    );
    const badOctetRes = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: badOctetForm,
    });
    assert.equal(badOctetRes.status, 400);
    const badOctetBody = await badOctetRes.json();
    assert.match(badOctetBody.error, /image file signature/i);

    // 3rd request triggers 429 rate limit
    const rateLimitedRes = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
    });
    assert.equal(rateLimitedRes.status, 429);
    assert.equal(rateLimitedRes.headers.get("x-ratelimit-remaining"), "0");
  } finally {
    await srv.close();
  }
});

test("Direct Gemini fallback sends x-goog-api-key header instead of URL query secret and retries 5xx", async () => {
  /** @type {Array<{ url: string; headers: Record<string, string> }>} */
  const seenRequests = [];
  let roboflowAttempts = 0;
  const srv = await startTestServer({
    env: {
      ROBOFLOW_API_KEY: "rf_test_key",
      GEMINI_API_KEY: "gemini_header_secret",
      UPSTREAM_MAX_RETRIES: "1",
    },
    fetchImpl: async (url, init) => {
      seenRequests.push({
        url: String(url),
        headers: /** @type {Record<string, string>} */ (init?.headers ?? {}),
      });
      if (String(url).includes("detect.roboflow.com")) {
        roboflowAttempts += 1;
        return new Response(JSON.stringify({ error: { message: "bad gateway" } }), {
          status: 502,
          headers: { "Content-Type": "application/json" },
        });
      }
      return new Response(
        JSON.stringify({
          candidates: [
            {
              content: {
                parts: [
                  {
                    text: JSON.stringify({
                      items: [{ name: "Upma", calories_kcal: 210 }],
                      meal_totals: { total_calories_kcal: 210 },
                    }),
                  },
                ],
              },
            },
          ],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
    },
  });

  try {
    const form = new FormData();
    form.append(
      "image",
      new Blob([Buffer.from([0xff, 0xd8, 0xff, 0xe0])], { type: "application/octet-stream" }),
      "meal.jpg"
    );
    const res = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form,
    });
    assert.equal(res.status, 200);
    assert.equal(roboflowAttempts, 2);
    const geminiCall = seenRequests.find((r) => String(r.url).includes("generativelanguage.googleapis.com"));
    assert.ok(geminiCall);
    assert.equal(String(geminiCall.url).includes("key="), false);
    assert.equal(geminiCall.headers["x-goog-api-key"], "gemini_header_secret");
  } finally {
    await srv.close();
  }
});
