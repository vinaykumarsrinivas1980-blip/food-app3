import assert from "node:assert/strict";
import http from "node:http";
import test from "node:test";
import express from "express";
import multer from "multer";

import { createApp, logEvent, logger } from "../server.js";
import { envSchema } from "../src/config.js";
import {
  AppError,
  type BackendMetrics,
  createErrorHandler,
  notFoundHandler,
  UpstreamTimeoutError,
  ValidationError,
} from "../src/errors.js";
import { startTestServer } from "./test_helpers.js";

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

test("X-Request-Id middleware generates UUID, passes through valid headers, and regenerates invalid headers", async (t) => {
  const infoMock = t.mock.method(logger, "info");
  const srv = await startTestServer({ env: {} });
  try {
    const generatedRes = await fetch(`${srv.baseUrl}/health`);
    assert.equal(generatedRes.status, 200);
    const generatedId = generatedRes.headers.get("x-request-id");
    assert.ok(generatedId);
    assert.match(generatedId, UUID_REGEX);

    const customId = "client-req_123.abc";
    const passthroughRes = await fetch(`${srv.baseUrl}/health`, {
      headers: { "X-Request-Id": customId },
    });
    assert.equal(passthroughRes.status, 200);
    assert.equal(passthroughRes.headers.get("x-request-id"), customId);

    const invalidSpaceRes = await fetch(`${srv.baseUrl}/health`, {
      headers: { "X-Request-Id": "bad id with spaces!" },
    });
    assert.equal(invalidSpaceRes.status, 200);
    const regeneratedFromSpace = invalidSpaceRes.headers.get("x-request-id");
    assert.ok(regeneratedFromSpace);
    assert.notEqual(regeneratedFromSpace, "bad id with spaces!");
    assert.match(regeneratedFromSpace, UUID_REGEX);

    const tooLongId = "a".repeat(129);
    const tooLongRes = await fetch(`${srv.baseUrl}/health`, {
      headers: { "X-Request-Id": tooLongId },
    });
    assert.equal(tooLongRes.status, 200);
    const regeneratedFromLength = tooLongRes.headers.get("x-request-id");
    assert.ok(regeneratedFromLength);
    assert.notEqual(regeneratedFromLength, tooLongId);
    assert.match(regeneratedFromLength, UUID_REGEX);

    const httpLogCalls = infoMock.mock.calls.filter(
      (c) => c.arguments[1] === "http_request"
    );
    assert.ok(
      httpLogCalls.some(
        (c) =>
          (c.arguments[0] as Record<string, unknown>).requestId === customId
      )
    );
  } finally {
    await srv.close();
  }
});

test("error JSON bodies include requestId across 404, 400, 413, and 429 responses", async () => {
  const srv = await startTestServer({
    env: {
      ROBOFLOW_API_KEY: "rf_test_key",
      RATE_LIMIT_MAX: "2",
      RATE_LIMIT_WINDOW_MS: "60000",
    },
    maxUploadBytes: 64,
  });
  try {
    const req404 = "trace-404-check";
    const res404 = await fetch(`${srv.baseUrl}/missing-route`, {
      headers: { "X-Request-Id": req404 },
    });
    assert.equal(res404.status, 404);
    assert.equal(res404.headers.get("x-request-id"), req404);
    const body404 = (await res404.json()) as {
      success: boolean;
      error: string;
      requestId: string;
    };
    assert.equal(body404.success, false);
    assert.equal(body404.requestId, req404);

    const req400Json = "trace-400-json";
    const res400Json = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Request-Id": req400Json,
      },
      body: "{broken-json",
    });
    assert.equal(res400Json.status, 400);
    const body400Json = (await res400Json.json()) as {
      success: boolean;
      requestId: string;
    };
    assert.equal(body400Json.success, false);
    assert.equal(body400Json.requestId, req400Json);

    const twoFilesForm = new FormData();
    twoFilesForm.append(
      "image",
      new Blob([Buffer.from([1, 2])], { type: "image/jpeg" }),
      "one.jpg"
    );
    twoFilesForm.append(
      "image",
      new Blob([Buffer.from([3, 4])], { type: "image/jpeg" }),
      "two.jpg"
    );
    const req400Multer = "trace-400-multer";
    const res400Multer = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      headers: { "X-Request-Id": req400Multer },
      body: twoFilesForm,
    });
    assert.equal(res400Multer.status, 400);
    const body400Multer = (await res400Multer.json()) as {
      success: boolean;
      requestId: string;
    };
    assert.equal(body400Multer.success, false);
    assert.equal(body400Multer.requestId, req400Multer);

    const largeForm = new FormData();
    largeForm.append(
      "image",
      new Blob([Buffer.alloc(128, 7)], { type: "image/jpeg" }),
      "big.jpg"
    );
    const req413 = "trace-413-size";
    const res413 = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      headers: { "X-Request-Id": req413 },
      body: largeForm,
    });
    assert.equal(res413.status, 413);
    const body413 = (await res413.json()) as {
      success: boolean;
      requestId: string;
    };
    assert.equal(body413.success, false);
    assert.equal(body413.requestId, req413);

    const req429 = "trace-429-limit";
    const res429 = await fetch(`${srv.baseUrl}/analyze-meal`, {
      method: "POST",
      headers: { "X-Request-Id": req429 },
    });
    assert.equal(res429.status, 429);
    const body429 = (await res429.json()) as {
      success: boolean;
      requestId: string;
    };
    assert.equal(body429.success, false);
    assert.equal(body429.requestId, req429);
  } finally {
    await srv.close();
  }
});

test("createApp logs cors_wildcard_in_production only when NODE_ENV=production and CORS is wildcard", (t) => {
  const warnMock = t.mock.method(logger, "warn");

  createApp({ env: { NODE_ENV: "production", LOG_LEVEL: "silent" } });
  const wildcardCalls = warnMock.mock.calls.filter(
    (c) => c.arguments[1] === "cors_wildcard_in_production"
  );
  assert.equal(wildcardCalls.length, 1);
  assert.deepEqual(wildcardCalls[0].arguments[0], {
    message: "CORS_ORIGINS is wildcard '*' in production",
  });

  warnMock.mock.resetCalls();

  createApp({
    env: {
      NODE_ENV: "production",
      CORS_ORIGINS: "https://meal.example.com",
      LOG_LEVEL: "silent",
    },
  });
  const strictCalls = warnMock.mock.calls.filter(
    (c) => c.arguments[1] === "cors_wildcard_in_production"
  );
  assert.equal(strictCalls.length, 0);

  createApp({ env: { NODE_ENV: "development", LOG_LEVEL: "silent" } });
  const devCalls = warnMock.mock.calls.filter(
    (c) => c.arguments[1] === "cors_wildcard_in_production"
  );
  assert.equal(devCalls.length, 0);
});

test("envSchema validates NODE_ENV and createApp rejects invalid environment configuration", () => {
  const defaults = envSchema.parse({});
  assert.equal(defaults.NODE_ENV, "development");
  assert.equal(envSchema.parse({ NODE_ENV: "test" }).NODE_ENV, "test");
  assert.equal(
    envSchema.parse({ NODE_ENV: "production" }).NODE_ENV,
    "production"
  );

  assert.throws(() => createApp({ env: { NODE_ENV: "staging" } }));
});

test("createErrorHandler handles AppError, ValidationError, UpstreamTimeoutError, MulterError, and unhandled errors with requestId", async () => {
  const events: Array<{
    level: string;
    message: string;
    meta?: Record<string, unknown>;
  }> = [];
  const metrics: BackendMetrics = {
    requestsTotal: 0,
    analyzeMealTotal: 0,
    analyzeMealSuccess: 0,
    analyzeMealFallback: 0,
    analyzeMealErrors: 0,
    unhandledErrors: 0,
  };

  const testApp = express();
  testApp.use((req, res, next) => {
    const rid = req.headers["x-request-id"];
    if (typeof rid === "string") {
      res.locals.requestId = rid;
    }
    next();
  });

  testApp.get("/validation-error", () => {
    throw new ValidationError("Bad portion input");
  });
  testApp.get("/timeout-error", () => {
    throw new UpstreamTimeoutError("Upstream timed out");
  });
  testApp.get("/bad-gateway-error", () => {
    throw new AppError("Upstream failed", {
      statusCode: 502,
      code: "UPSTREAM_BAD_GATEWAY",
    });
  });
  testApp.get("/default-app-error", () => {
    throw new AppError("Default failure");
  });
  testApp.get("/multer-error", () => {
    throw new multer.MulterError("LIMIT_UNEXPECTED_FILE", "badfield");
  });
  testApp.get("/unhandled-error", () => {
    throw new Error("Unexpected crash");
  });
  testApp.get("/unhandled-non-error", (_req, _res, next) => {
    next("string-failure");
  });

  testApp.use(notFoundHandler);
  testApp.use(
    createErrorHandler({
      metrics,
      logEvent: (level, message, meta) => {
        events.push({ level, message, meta });
      },
    })
  );

  const server = http.createServer(testApp);
  await new Promise<void>((resolve) =>
    server.listen(0, "127.0.0.1", () => resolve())
  );
  const address = server.address();
  if (!address || typeof address === "string") {
    throw new Error("Expected numeric port");
  }
  const baseUrl = `http://127.0.0.1:${address.port}`;

  try {
    const validationRes = await fetch(`${baseUrl}/validation-error`, {
      headers: { "X-Request-Id": "rid-val" },
    });
    assert.equal(validationRes.status, 400);
    assert.deepEqual(await validationRes.json(), {
      success: false,
      error: "Bad portion input",
      code: "VALIDATION_ERROR",
      requestId: "rid-val",
    });

    const timeoutRes = await fetch(`${baseUrl}/timeout-error`, {
      headers: { "X-Request-Id": "rid-timeout" },
    });
    assert.equal(timeoutRes.status, 504);
    assert.deepEqual(await timeoutRes.json(), {
      success: false,
      error: "Upstream timed out",
      code: "UPSTREAM_TIMEOUT",
      requestId: "rid-timeout",
    });

    const gatewayRes = await fetch(`${baseUrl}/bad-gateway-error`, {
      headers: { "X-Request-Id": "rid-502" },
    });
    assert.equal(gatewayRes.status, 502);
    assert.deepEqual(await gatewayRes.json(), {
      success: false,
      error: "Upstream failed",
      code: "UPSTREAM_BAD_GATEWAY",
      requestId: "rid-502",
    });

    const defaultAppRes = await fetch(`${baseUrl}/default-app-error`);
    assert.equal(defaultAppRes.status, 500);
    assert.deepEqual(await defaultAppRes.json(), {
      success: false,
      error: "Default failure",
      code: "INTERNAL_ERROR",
    });

    const multerRes = await fetch(`${baseUrl}/multer-error`, {
      headers: { "X-Request-Id": "rid-multer" },
    });
    assert.equal(multerRes.status, 400);
    const multerBody = (await multerRes.json()) as {
      success: boolean;
      requestId: string;
    };
    assert.equal(multerBody.success, false);
    assert.equal(multerBody.requestId, "rid-multer");

    const unhandledRes = await fetch(`${baseUrl}/unhandled-error`, {
      headers: { "X-Request-Id": "rid-500" },
    });
    assert.equal(unhandledRes.status, 500);
    assert.deepEqual(await unhandledRes.json(), {
      success: false,
      error: "Internal server error.",
      requestId: "rid-500",
    });

    const nonErrorRes = await fetch(`${baseUrl}/unhandled-non-error`);
    assert.equal(nonErrorRes.status, 500);
    assert.deepEqual(await nonErrorRes.json(), {
      success: false,
      error: "Internal server error.",
    });

    assert.equal(metrics.analyzeMealErrors, 1);
    assert.equal(metrics.unhandledErrors, 2);
    assert.ok(events.some((e) => e.message === "app_error"));
    assert.ok(
      events.some(
        (e) =>
          e.message === "unhandled_request_error" &&
          e.meta?.error === "Unknown error"
      )
    );
  } finally {
    await new Promise<void>((resolve) => server.close(() => resolve()));
  }
});

test("logEvent falls back to logger.info for unknown log levels", (t) => {
  const infoMock = t.mock.method(logger, "info");
  logEvent("nonexistent_level", "fallback_message", { key: "value" });
  assert.equal(infoMock.mock.calls.length, 1);
  assert.deepEqual(infoMock.mock.calls[0].arguments[0], { key: "value" });
  assert.equal(infoMock.mock.calls[0].arguments[1], "fallback_message");
});
