import { z } from "zod";

export const DEFAULT_WORKSPACE_NAME = "vinays-workspace-qo2yi";
export const DEFAULT_WORKFLOW_ID =
  "indian-meal-nutrition-json-analyzer-1785338666664";
export const DEFAULT_MAX_FILE_SIZE_MB = 10;

export const ALLOWED_IMAGE_MIME_TYPES = new Set<string>([
  "image/jpeg",
  "image/jpg",
  "image/png",
  "image/webp",
  "image/heic",
  "image/heif",
  "application/octet-stream",
]);

export const envSchema = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
  ROBOFLOW_API_KEY: z.string().optional(),
  GEMINI_API_KEY: z.string().optional(),
  ROBOFLOW_WORKSPACE: z.string().min(1).default(DEFAULT_WORKSPACE_NAME),
  ROBOFLOW_WORKFLOW_ID: z.string().min(1).default(DEFAULT_WORKFLOW_ID),
  LOG_LEVEL: z
    .enum(["fatal", "error", "warn", "info", "debug", "trace", "silent"])
    .default("info"),
  CORS_ORIGINS: z.string().optional(),
  ALLOWED_ORIGINS: z.string().optional(),
  MAX_FILE_SIZE_MB: z.coerce
    .number()
    .int()
    .min(1)
    .max(50)
    .default(DEFAULT_MAX_FILE_SIZE_MB),
  RATE_LIMIT_WINDOW_MS: z.coerce.number().int().min(1000).default(60_000),
  RATE_LIMIT_MAX: z.coerce.number().int().min(1).default(60),
  UPSTREAM_TIMEOUT_MS: z.coerce
    .number()
    .int()
    .min(100)
    .max(120_000)
    .default(15_000),
  UPSTREAM_MAX_RETRIES: z.coerce.number().int().min(0).max(5).default(1),
});

export type BackendEnv = z.infer<typeof envSchema>;

export function resolveMaxUploadBytes(env: BackendEnv): number {
  return env.MAX_FILE_SIZE_MB * 1024 * 1024;
}

/**
 * Resolves CORS origin policy from `CORS_ORIGINS` or `ALLOWED_ORIGINS` (`*` or comma-separated list).
 */
export function resolveCorsOrigin(
  rawOrigins?: string
):
  | string
  | ((
      origin: string | undefined,
      cb: (err: Error | null, allow?: boolean) => void
    ) => void) {
  const trimmed = (rawOrigins ?? "*").trim();
  if (!trimmed || trimmed === "*") {
    return "*";
  }
  const allowed = new Set(
    trimmed
      .split(",")
      .map((entry) => entry.trim())
      .filter(Boolean)
  );
  return (origin, callback) => {
    if (!origin || allowed.has(origin)) {
      callback(null, true);
      return;
    }
    callback(null, false);
  };
}
