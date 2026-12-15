import type { Express, RequestHandler } from "express";
import fs from "fs";
import path from "path";
import type multer from "multer";
import { z } from "zod";
import type { BackendEnv } from "../config.js";
import type { BackendMetrics, LogEventFn } from "../errors.js";
import {
  fetchWithTimeoutAndRetry,
  runDirectGeminiVision,
} from "../gemini_vision.js";
import {
  analyzeMealQuerySchema,
  uploadedFileSchema,
  upstreamMealOutputSchema,
  validateImageBufferContent,
  validateRequest,
} from "../schemas.js";

function cleanupTempFiles(
  files: Express.Multer.File[],
  logEvent: LogEventFn
): void {
  for (const file of files) {
    if (file?.path && fs.existsSync(file.path)) {
      try {
        fs.unlinkSync(file.path);
      } catch (err) {
        logEvent("error", "Failed to delete temp file", {
          file: path.basename(file.path),
          error: err instanceof Error ? err.message : String(err),
        });
      }
    }
  }
}

function mapUpstreamError(result: unknown): string {
  const rawStr = typeof result === "string" ? result : JSON.stringify(result);
  if (rawStr.includes("max_tokens")) {
    return "Gemini token limit reached (max_tokens). In your Roboflow workflow editor, increase max_tokens or change thinking_level to low for step 'meal_nutrition_analyzer'. You can also calculate nutrition instantly below using the Text & Portion entry.";
  }
  return "Meal analysis failed. Please try again or use text entry.";
}

export function registerAnalyzeMealRoute(
  app: Express,
  {
    upload,
    analyzeRateLimiter,
    parsedEnv,
    maxUploadBytes,
    fetchImpl,
    metrics,
    logEvent,
  }: {
    upload: multer.Multer;
    analyzeRateLimiter: RequestHandler;
    parsedEnv: BackendEnv;
    maxUploadBytes: number;
    fetchImpl: typeof fetch;
    metrics: BackendMetrics;
    logEvent: LogEventFn;
  }
): void {
  const fileConstraintSchema = uploadedFileSchema.extend({
    size: z.number().int().positive().max(maxUploadBytes),
  });

  app.post(
    "/analyze-meal",
    analyzeRateLimiter,
    validateRequest({ query: analyzeMealQuerySchema }),
    upload.any(),
    async (req, res) => {
      metrics.analyzeMealTotal += 1;
      const files = Array.isArray(req.files)
        ? req.files
        : req.file
          ? [req.file]
          : [];

      try {
        if (!parsedEnv.ROBOFLOW_API_KEY) {
          metrics.analyzeMealErrors += 1;
          res.status(500).json({
            success: false,
            error: "ROBOFLOW_API_KEY environment variable is not configured.",
          });
          return;
        }

        if (files.length === 0) {
          metrics.analyzeMealErrors += 1;
          res.status(400).json({ success: false, error: "No image uploaded" });
          return;
        }
        if (files.length > 1) {
          metrics.analyzeMealErrors += 1;
          res.status(400).json({
            success: false,
            error: "Only one image file may be uploaded per request.",
          });
          return;
        }

        const validatedFile = fileConstraintSchema.safeParse(files[0]);
        if (!validatedFile.success) {
          metrics.analyzeMealErrors += 1;
          res.status(400).json({
            success: false,
            error:
              validatedFile.error.issues[0]?.message ||
              "Invalid uploaded file.",
          });
          return;
        }

        const imageBuffer = fs.readFileSync(validatedFile.data.path);
        const contentCheck = validateImageBufferContent(
          imageBuffer,
          validatedFile.data.mimetype
        );
        if (!contentCheck.valid) {
          metrics.analyzeMealErrors += 1;
          res.status(400).json({
            success: false,
            error: contentCheck.reason || "Invalid image content.",
          });
          return;
        }

        const base64Image = imageBuffer.toString("base64");
        const response = await fetchWithTimeoutAndRetry(
          `https://detect.roboflow.com/infer/workflows/${parsedEnv.ROBOFLOW_WORKSPACE}/${parsedEnv.ROBOFLOW_WORKFLOW_ID}`,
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

        const result = (await response.json()) as {
          outputs?: unknown[];
          error?: { message?: unknown };
        } & Record<string, unknown>;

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
            if (directResult?.success) {
              metrics.analyzeMealFallback += 1;
              metrics.analyzeMealSuccess += 1;
              res.json(directResult);
              return;
            }
          }
          metrics.analyzeMealErrors += 1;
          const safeStatus =
            response.status >= 400 && response.status < 600
              ? response.status
              : 502;
          res.status(safeStatus).json({
            success: false,
            error: mapUpstreamError(result),
          });
          return;
        }

        const rawOutput =
          result?.outputs?.[0] ??
          (Array.isArray(result) ? result[0] : undefined) ??
          result;
        const validatedOutput = upstreamMealOutputSchema.safeParse(rawOutput);
        if (!validatedOutput.success) {
          metrics.analyzeMealErrors += 1;
          logEvent("warn", "Upstream meal payload failed schema validation", {
            issue: validatedOutput.error.issues[0]?.message,
          });
          res.status(502).json({
            success: false,
            error: "Upstream returned an invalid meal analysis payload.",
          });
          return;
        }

        const output = validatedOutput.data;
        if (output.json_parse_error === true) {
          metrics.analyzeMealErrors += 1;
          res.json({
            success: false,
            error: "Nutrition JSON could not be parsed.",
          });
          return;
        }

        const items = output.items ?? [];
        const hasFood = output.is_food !== false && items.length > 0;
        if (!hasFood) {
          res.json({
            success: false,
            is_food: false,
            error:
              "No food detected in this image. Please upload a clear photo of your meal.",
            scale_reference: output.scale_reference,
            reference_object: output.reference_object,
            items: [],
            meal_totals: output.meal_totals,
            disclaimer: output.disclaimer,
          });
          return;
        }

        metrics.analyzeMealSuccess += 1;
        res.json({
          success: true,
          is_food: true,
          scale_reference: output.scale_reference,
          reference_object: output.reference_object,
          items,
          meal_totals: output.meal_totals,
          disclaimer: output.disclaimer,
        });
      } catch (err) {
        metrics.analyzeMealErrors += 1;
        logEvent("error", "analyze-meal failed", {
          error: err instanceof Error ? err.message : String(err),
        });
        res.status(500).json({
          success: false,
          error: "Unable to analyze meal image right now. Please try again.",
        });
      } finally {
        cleanupTempFiles(files, logEvent);
      }
    }
  );
}
