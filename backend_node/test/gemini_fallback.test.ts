import assert from "node:assert/strict";
import test from "node:test";

import { startTestServer } from "./test_helpers.js";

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
        return new Response(
          JSON.stringify({ error: { message: "upstream down" } }),
          { status: 502, headers: { "Content-Type": "application/json" } }
        );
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
    form.append(
      "image",
      new Blob([Buffer.from([4, 5, 6])], { type: "image/jpeg" }),
      "meal.jpg"
    );
    const res = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form,
    });
    assert.equal(res.status, 200);
    const body = (await res.json()) as {
      success: boolean;
      items: Array<{ name: string }>;
    };
    assert.equal(callCount, 2);
    assert.equal(body.success, true);
    assert.equal(body.items[0].name, "Idli");

    const metricsRes = await fetch(`${srv.baseUrl}/metrics`);
    const metrics = (await metricsRes.json()) as {
      analyzeMealFallback: number;
    };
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
    const body = (await res.json()) as { success: boolean; error: string };
    assert.equal(body.success, false);
    assert.match(body.error, /exceeds the maximum allowed size/);
  } finally {
    await srv.close();
  }
});

test("Direct Gemini fallback sends x-goog-api-key header instead of URL query secret and retries 5xx", async () => {
  const seenRequests: Array<{ url: string; headers: Record<string, string> }> =
    [];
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
        headers: (init?.headers ?? {}) as Record<string, string>,
      });
      if (String(url).includes("detect.roboflow.com")) {
        roboflowAttempts += 1;
        return new Response(
          JSON.stringify({ error: { message: "bad gateway" } }),
          { status: 502, headers: { "Content-Type": "application/json" } }
        );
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
      new Blob([Buffer.from([0xff, 0xd8, 0xff, 0xe0])], {
        type: "application/octet-stream",
      }),
      "meal.jpg"
    );
    const res = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form,
    });
    assert.equal(res.status, 200);
    assert.equal(roboflowAttempts, 2);
    const geminiCall = seenRequests.find((r) =>
      String(r.url).includes("generativelanguage.googleapis.com")
    );
    assert.ok(geminiCall);
    assert.equal(String(geminiCall.url).includes("key="), false);
    assert.equal(geminiCall.headers["x-goog-api-key"], "gemini_header_secret");
  } finally {
    await srv.close();
  }
});
