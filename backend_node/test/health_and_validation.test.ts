import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";

import { startTestServer } from "./test_helpers.js";

test("GET /, /health, and /metrics report service health, security headers, and telemetry", async () => {
  const srv = await startTestServer({
    env: { ROBOFLOW_API_KEY: "rf_test_key" },
  });
  try {
    const rootRes = await fetch(`${srv.baseUrl}/`);
    assert.equal(rootRes.status, 200);
    assert.equal(rootRes.headers.get("access-control-allow-origin"), "*");
    assert.equal(rootRes.headers.get("x-content-type-options"), "nosniff");
    const rootJson = (await rootRes.json()) as {
      status: string;
      configured: { roboflow: boolean; geminiFallback: boolean };
    };
    assert.equal(rootJson.status, "healthy");
    assert.equal(rootJson.configured.roboflow, true);
    assert.equal(rootJson.configured.geminiFallback, false);

    const healthRes = await fetch(`${srv.baseUrl}/health`);
    assert.equal(healthRes.status, 200);

    const metricsRes = await fetch(`${srv.baseUrl}/metrics`);
    assert.equal(metricsRes.status, 200);
    const metrics = (await metricsRes.json()) as {
      requestsTotal: number;
      analyzeMealTotal: number;
    };
    assert.ok(metrics.requestsTotal >= 2);
    assert.equal(metrics.analyzeMealTotal, 0);
  } finally {
    await srv.close();
  }
});

test("GET /, /health, and /metrics reject unexpected query parameters strictly", async () => {
  const srv = await startTestServer({ env: {} });
  try {
    for (const endpoint of ["/", "/health", "/metrics"]) {
      const res = await fetch(`${srv.baseUrl}${endpoint}?unexpected=1`);
      assert.equal(res.status, 400);
      const body = (await res.json()) as { success: boolean };
      assert.equal(body.success, false);
    }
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
    const badJsonBody = (await badJsonRes.json()) as {
      success: boolean;
      error: string;
    };
    assert.equal(badJsonBody.success, false);
    assert.equal(badJsonBody.error, "Invalid JSON request body.");

    const notFoundRes = await fetch(`${srv.baseUrl}/non-existent`);
    assert.equal(notFoundRes.status, 404);
    const notFoundBody = (await notFoundRes.json()) as {
      success: boolean;
      error: string;
    };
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
      ALLOWED_ORIGINS: "https://app.example.test",
      RATE_LIMIT_MAX: "2",
      RATE_LIMIT_WINDOW_MS: "60000",
    },
    fetchImpl: async () =>
      new Response(
        JSON.stringify({
          outputs: [
            { is_food: true, items: [{ name: "Poha", calories_kcal: 250 }] },
          ],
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
    assert.equal(
      blockedOriginRes.headers.get("access-control-allow-origin"),
      null
    );

    const badQueryRes = await fetch(
      `${srv.baseUrl}/analyze-meal?confidence_threshold=2.5`,
      { method: "POST" }
    );
    assert.equal(badQueryRes.status, 400);

    const badOctetForm = new FormData();
    badOctetForm.append(
      "image",
      new Blob([Buffer.from("not-an-image-bytes")], {
        type: "application/octet-stream",
      }),
      "fake.bin"
    );
    const badOctetRes = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: badOctetForm,
    });
    assert.equal(badOctetRes.status, 400);
    const badOctetBody = (await badOctetRes.json()) as { error: string };
    assert.match(badOctetBody.error, /image file signature/i);

    const rateLimitedRes = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
    });
    assert.equal(rateLimitedRes.status, 429);
    assert.equal(rateLimitedRes.headers.get("x-ratelimit-remaining"), "0");
    assert.equal(fs.readdirSync(srv.uploadDir).length, 0);
  } finally {
    await srv.close();
  }
});
