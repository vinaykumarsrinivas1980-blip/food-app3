// @ts-check
import express from "express";
import cors from "cors";
import helmet from "helmet";
import multer from "multer";
import dotenv from "dotenv";
import pino from "pino";
import fs from "fs";
import path from "path";
import { pathToFileURL } from "url";
import { z } from "zod";

import {
  MAX_UPLOAD_BYTES,
  envSchema,
  resolveCorsOrigin,
} from "./src/config.js";
import { createErrorHandler, notFoundHandler } from "./src/errors.js";
import {
  fetchWithTimeoutAndRetry,
  runDirectGeminiVision,
} from "./src/gemini_vision.js";
import { createRateLimiter } from "./src/rate_limiter.js";
import {
  analyzeMealQuerySchema,
  uploadedFileSchema,
  upstreamMealOutputSchema,
  validateImageBufferContent,
} from "./src/schemas.js";

dotenv.config({ quiet: true });

export { runDirectGeminiVision };

export const logger = pino({
  name: "indian-meal-nutrition-backend",
  level: process.env.LOG_LEVEL || "info",
});

/**
 * Logs structured JSON events via pino.
 * @param {string} level
 * @param {string} message
 * @param {Record<string, unknown>} [meta]
 */
export function logEvent(level, message, meta = {}) {
  const loggerMap = /** @type {Record<string, unknown>} */ (/** @type {unknown} */ (logger));
  const candidate = loggerMap[level];
  const fn =
    typeof candidate === "function"
      ? candidate.bind(logger)
      : logger.info.bind(logger);
  fn(meta, message);
}

/**
 * Creates the Express application with injected configuration and fetch implementation.
 * @param {{
 *   fetchImpl?: typeof fetch;
 *   uploadDir?: string;
 *   env?: Record<string, string | undefined>;
 *   maxUploadBytes?: number;
 * }} [options]
 */
export function createApp({
  fetchImpl = fetch,
  uploadDir = "uploads/",
  env = process.env,
  maxUploadBytes = MAX_UPLOAD_BYTES,
} = {}) {
  const parsedEnv = envSchema.parse(env);
  const app = express();
  const startedAt = Date.now();
  const workspaceName = parsedEnv.ROBOFLOW_WORKSPACE;
  const workflowId = parsedEnv.ROBOFLOW_WORKFLOW_ID;

  const metrics = {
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

  app.use(helmet({ crossOriginResourcePolicy: false }));
  app.use(
    cors({
      origin: resolveCorsOrigin(parsedEnv.CORS_ORIGINS),
      methods: ["GET", "POST", "OPTIONS"],
    })
  );
  app.use(express.json({ limit: "2mb" }));
  app.use((req, res, next) => {
    const start = Date.now();
    metrics.requestsTotal += 1;
    res.on("finish", () => {
      logEvent("info", "http_request", {
        method: req.method,
        path: req.path,
        status: res.statusCode,
        durationMs: Date.now() - start,
      });
    });
    next();
  });

  const upload = multer({
    dest: uploadDir,
    limits: { fileSize: maxUploadBytes, files: 1 },
  });

  const analyzeRateLimiter = createRateLimiter({
    windowMs: parsedEnv.RATE_LIMIT_WINDOW_MS,
    maxRequests: parsedEnv.RATE_LIMIT_MAX,
  });

  const healthPayload = () => ({
    status: "healthy",
    service: "Indian Meal Nutrition Analyzer Node Backend",
    workspace: workspaceName,
    workflow_id: workflowId,
    uptimeSeconds: Math.floor((Date.now() - startedAt) / 1000),
    configured: {
      roboflow: Boolean(parsedEnv.ROBOFLOW_API_KEY),
      geminiFallback: Boolean(parsedEnv.GEMINI_API_KEY),
    },
  });

  app.get("/", (_req, res) => res.json(healthPayload()));
  app.get("/health", (_req, res) => res.json(healthPayload()));
  app.get("/metrics", (_req, res) => {
    res.json({
      uptimeSeconds: Math.floor((Date.now() - startedAt) / 1000),
      ...metrics,
    });
  });

  app.post("/analyze-meal", analyzeRateLimiter, upload.any(), async (req, res) => {
    metrics.analyzeMealTotal += 1;

    const queryResult = analyzeMealQuerySchema.safeParse(req.query);
    if (!queryResult.success) {
      metrics.analyzeMealErrors += 1;
      return res.status(400).json({
        success: false,
        error: queryResult.error.issues[0]?.message || "Invalid query parameters.",
      });
    }

    if (!parsedEnv.ROBOFLOW_API_KEY) {
      metrics.analyzeMealErrors += 1;
      return res.status(500).json({
        success: false,
        error: "ROBOFLOW_API_KEY environment variable is not configured.",
      });
    }

    const files = Array.isArray(req.files) ? req.files : req.file ? [req.file] : [];
    const uploadedFile = files[0];
    if (!uploadedFile) {
      metrics.analyzeMealErrors += 1;
      return res.status(400).json({ success: false, error: "No image uploaded" });
    }

    const cleanupFile = () => {
      if (uploadedFile?.path && fs.existsSync(uploadedFile.path)) {
        try {
          fs.unlinkSync(uploadedFile.path);
        } catch (err) {
          logEvent("error", "Failed to delete temp file", {
            file: path.basename(uploadedFile.path),
            error: err instanceof Error ? err.message : String(err),
          });
        }
      }
    };

    const validatedFile = uploadedFileSchema
      .extend({ size: z.number().int().positive().max(maxUploadBytes) })
      .safeParse(uploadedFile);

    if (!validatedFile.success) {
      metrics.analyzeMealErrors += 1;
      cleanupFile();
      return res.status(400).json({
        success: false,
        error: validatedFile.error.issues[0]?.message || "Invalid uploaded file.",
      });
    }

    try {
      const imageBuffer = fs.readFileSync(validatedFile.data.path);
      const contentCheck = validateImageBufferContent(
        imageBuffer,
        validatedFile.data.mimetype
      );
      if (!contentCheck.valid) {
        metrics.analyzeMealErrors += 1;
        return res.status(400).json({
          success: false,
          error: contentCheck.reason || "Invalid image content.",
        });
      }

      const base64Image = imageBuffer.toString("base64");
      const response = await fetchWithTimeoutAndRetry(
        `https://detect.roboflow.com/infer/workflows/${workspaceName}/${workflowId}`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            api_key: parsedEnv.ROBOFLOW_API_KEY,
            inputs: { image: { type: "base64", value: base64Image } },
          }),
        },
        {
          fetchImpl,
          timeoutMs: parsedEnv.UPSTREAM_TIMEOUT_MS,
          maxRetries: parsedEnv.UPSTREAM_MAX_RETRIES,
          logEvent,
        }
      );

      /** @type {any} */
      const result = await response.json();

      if (!response.ok) {
        logEvent("warn", "Roboflow returned non-OK status", {
          status: response.status,
        });

        if (parsedEnv.GEMINI_API_KEY) {
          const directResult = await runDirectGeminiVision(base64Image, {
            apiKey: parsedEnv.GEMINI_API_KEY,
            fetchImpl,
            timeoutMs: parsedEnv.UPSTREAM_TIMEOUT_MS,
            maxRetries: parsedEnv.UPSTREAM_MAX_RETRIES,
            logEvent,
          });
          if (directResult && directResult.success) {
            metrics.analyzeMealFallback += 1;
            metrics.analyzeMealSuccess += 1;
            return res.json(directResult);
          }
        }

        metrics.analyzeMealErrors += 1;
        let friendlyMessage =
          "Meal analysis failed. Please try again or use text entry.";
        const rawErrorStr =
          typeof result === "string" ? result : JSON.stringify(result);
        if (rawErrorStr.includes("max_tokens")) {
          friendlyMessage =
            "Gemini token limit reached (max_tokens). In your Roboflow workflow editor, increase max_tokens or change thinking_level to low for step 'meal_nutrition_analyzer'. You can also calculate nutrition instantly below using the Text & Portion entry.";
        } else if (result?.error && typeof result.error.message === "string") {
          friendlyMessage = result.error.message;
        }

        return res.status(response.status).json({
          success: false,
          error: friendlyMessage,
        });
      }

      const rawOutput = result?.outputs?.[0] || result?.[0] || result;
      const validatedOutput = upstreamMealOutputSchema.safeParse(rawOutput);
      const output = validatedOutput.success ? validatedOutput.data : rawOutput;

      if (output?.json_parse_error === true) {
        metrics.analyzeMealErrors += 1;
        return res.json({
          success: false,
          error: "Nutrition JSON could not be parsed.",
        });
      }

      const items = Array.isArray(output?.items) ? output.items : [];
      const hasFood = output?.is_food !== false && items.length > 0;

      if (!hasFood) {
        return res.json({
          success: false,
          is_food: false,
          error:
            "No food detected in this image. Please upload a clear photo of your meal.",
          scale_reference: output?.scale_reference,
          reference_object: output?.reference_object,
          items: [],
          meal_totals: output?.meal_totals,
          disclaimer: output?.disclaimer,
        });
      }

      metrics.analyzeMealSuccess += 1;
      return res.json({
        success: true,
        is_food: true,
        scale_reference: output?.scale_reference,
        reference_object: output?.reference_object,
        items,
        meal_totals: output?.meal_totals,
        disclaimer: output?.disclaimer,
      });
    } catch (err) {
      metrics.analyzeMealErrors += 1;
      logEvent("error", "analyze-meal failed", {
        error: err instanceof Error ? err.message : String(err),
      });
      return res.status(500).json({
        success: false,
        error: "Unable to analyze meal image right now. Please try again.",
      });
    } finally {
      cleanupFile();
    }
  });

  app.use(notFoundHandler);
  app.use(createErrorHandler({ metrics, logEvent }));

  return app;
}

const isDirectExecution =
  process.argv[1] &&
  import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href;

if (isDirectExecution) {
  const PORT = process.env.PORT || 3000;
  const app = createApp();
  app.listen(Number(PORT), "0.0.0.0", () => {
    logEvent("info", "Node Express backend listening", { port: PORT });
  });
}
