import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";

import { startTestServer } from "./test_helpers.js";

test("POST /analyze-meal returns 500 when ROBOFLOW_API_KEY is missing", async () => {
  const srv = await startTestServer({ env: {} });
  try {
    const res = await fetch(`${srv.baseUrl}/analyze-meal`, { method: "POST" });
    assert.equal(res.status, 500);
    const body = (await res.json()) as { success: boolean; error: string };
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
    const body = (await res.json()) as { success: boolean; error: string };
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
      new Blob([Buffer.from("<script>alert(1)</script>")], {
        type: "text/html",
      }),
      "payload.html"
    );
    const res = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form,
    });
    assert.equal(res.status, 400);
    const body = (await res.json()) as { success: boolean; error: string };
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
                {
                  name: "Masala Dosa",
                  calories_kcal: 330,
                  estimated_weight_g: 180,
                },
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
    form.append(
      "image",
      new Blob([Buffer.from([1, 2, 3])], { type: "image/jpeg" }),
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
    assert.equal(body.success, true);
    assert.equal(body.items.length, 1);
    assert.equal(body.items[0].name, "Masala Dosa");
    assert.equal(fs.readdirSync(srv.uploadDir).length, 0);
  } finally {
    await srv.close();
  }
});

test("POST /analyze-meal handles non-food, parse error, and invalid schema payloads strictly", async () => {
  let mode: "nonfood" | "parse_error" | "invalid_schema" = "nonfood";
  const srv = await startTestServer({
    env: { ROBOFLOW_API_KEY: "rf_test_key" },
    fetchImpl: async () =>
      new Response(
        JSON.stringify({
          outputs: [
            mode === "nonfood"
              ? { is_food: false, items: [] }
              : mode === "parse_error"
                ? { json_parse_error: true }
                : { items: [{ name: "", calories_kcal: -50 }] },
          ],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      ),
  });

  try {
    const form1 = new FormData();
    form1.append(
      "image",
      new Blob([Buffer.from([1, 2])], { type: "image/png" }),
      "logo.png"
    );
    const nonFoodRes = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form1,
    });
    assert.equal(nonFoodRes.status, 200);
    const nonFoodBody = (await nonFoodRes.json()) as {
      success: boolean;
      is_food: boolean;
    };
    assert.equal(nonFoodBody.success, false);
    assert.equal(nonFoodBody.is_food, false);

    mode = "parse_error";
    const form2 = new FormData();
    form2.append(
      "image",
      new Blob([Buffer.from([1, 2])], { type: "image/png" }),
      "bad.png"
    );
    const badRes = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form2,
    });
    assert.equal(badRes.status, 200);
    const badBody = (await badRes.json()) as {
      success: boolean;
      error: string;
    };
    assert.equal(badBody.success, false);
    assert.match(badBody.error, /could not be parsed/);

    mode = "invalid_schema";
    const form3 = new FormData();
    form3.append(
      "image",
      new Blob([Buffer.from([1, 2])], { type: "image/png" }),
      "invalid.png"
    );
    const invalidRes = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      body: form3,
    });
    assert.equal(invalidRes.status, 502);
    const invalidBody = (await invalidRes.json()) as {
      success: boolean;
      error: string;
    };
    assert.equal(invalidBody.success, false);
    assert.match(invalidBody.error, /invalid meal analysis payload/i);
  } finally {
    await srv.close();
  }
});
