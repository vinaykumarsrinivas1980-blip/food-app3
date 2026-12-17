import cors from "cors";
import crypto from "crypto";
import dotenv from "dotenv";
import express, { type Express } from "express";
import fs from "fs";
import helmet from "helmet";
import multer from "multer";
import pino from "pino";

import {
  envSchema,
  resolveCorsOrigin,
  resolveMaxUploadBytes,
} from "./config.js";
import {
  type BackendMetrics,
  createErrorHandler,
  type LogEventFn,
  notFoundHandler,
} from "./errors.js";
import { createRateLimiter } from "./rate_limiter.js";
import { registerAnalyzeMealRoute } from "./routes/analyze_meal.js";
import { registerHealthRoutes } from "./routes/health.js";

dotenv.config({ quiet: true });

export const logger = pino({
  name: "indian-meal-nutrition-backend",
  level: process.env.LOG_LEVEL || "info",
});

export const logEvent: LogEventFn = (level, message, meta = {}) => {
  const loggerMap = logger as unknown as Record<string, unknown>;
  const candidate = loggerMap[level];
  const fn =
    typeof candidate === "function"
      ? (candidate as (obj: Record<string, unknown>, msg: string) => void).bind(
          logger
        )
      : logger.info.bind(logger);
  fn(meta, message);
};

export interface CreateAppOptions {
  fetchImpl?: typeof fetch;
  uploadDir?: string;
  env?: Record<string, string | undefined>;
  maxUploadBytes?: number;
}

const REQUEST_ID_HEADER_REGEX = /^[a-zA-Z0-9._-]{1,128}$/;

export function createApp({
  fetchImpl = fetch,
  uploadDir = "uploads/",
  env = process.env,
  maxUploadBytes,
}: CreateAppOptions = {}): Express {
  const parsedEnv = envSchema.parse(env);
  if (
    parsedEnv.NODE_ENV === "production" &&
    (parsedEnv.CORS_ORIGINS ?? parsedEnv.ALLOWED_ORIGINS ?? "*").trim() === "*"
  ) {
    logEvent("warn", "cors_wildcard_in_production", {
      message: "CORS_ORIGINS is wildcard '*' in production",
    });
  }
  const effectiveMaxUploadBytes =
    maxUploadBytes ?? resolveMaxUploadBytes(parsedEnv);
  const app = express();
  const startedAt = Date.now();

  const metrics: BackendMetrics = {
    requestsTotal: 0,
    analyzeMealTotal: 0,
    analyzeMealSuccess: 0,
    analyzeMealFallback: 0,
    analyzeMealErrors: 0,
    unhandledErrors: 0,
  };

  if (!fs.existsSync(uploadDir)) {
    fs.mkdirSync(uploadDir, { recursive: true });
  }

  app.use((req, res, next) => {
    const rawHeader = req.headers["x-request-id"];
    const requestId =
      typeof rawHeader === "string" && REQUEST_ID_HEADER_REGEX.test(rawHeader)
        ? rawHeader
        : crypto.randomUUID();
    res.setHeader("X-Request-Id", requestId);
    res.locals.requestId = requestId;
    next();
  });

  app.use((req, res, next) => {
    const start = Date.now();
    metrics.requestsTotal += 1;
    res.on("finish", () => {
      logEvent("info", "http_request", {
        requestId: res.locals.requestId,
        method: req.method,
        path: req.path,
        status: res.statusCode,
        durationMs: Date.now() - start,
      });
    });
    next();
  });

  app.use(helmet({ crossOriginResourcePolicy: false }));
  app.use(
    cors({
      origin: resolveCorsOrigin(
        parsedEnv.CORS_ORIGINS ?? parsedEnv.ALLOWED_ORIGINS
      ),
      methods: ["GET", "POST", "OPTIONS"],
    })
  );
  app.use(express.json({ limit: "2mb" }));

  const upload = multer({
    dest: uploadDir,
    limits: { fileSize: effectiveMaxUploadBytes, files: 1 },
  });

  const analyzeRateLimiter = createRateLimiter({
    windowMs: parsedEnv.RATE_LIMIT_WINDOW_MS,
    maxRequests: parsedEnv.RATE_LIMIT_MAX,
  });

  registerHealthRoutes(app, { startedAt, parsedEnv, metrics });
  registerAnalyzeMealRoute(app, {
    upload,
    analyzeRateLimiter,
    parsedEnv,
    maxUploadBytes: effectiveMaxUploadBytes,
    fetchImpl,
    metrics,
    logEvent,
  });

  app.use(notFoundHandler);
  app.use(createErrorHandler({ metrics, logEvent }));

  return app;
}
