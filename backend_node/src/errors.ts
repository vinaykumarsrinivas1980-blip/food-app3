import type { ErrorRequestHandler, Request, Response } from "express";
import multer from "multer";

export type LogEventFn = (
  level: string,
  message: string,
  meta?: Record<string, unknown>
) => void;

export interface BackendMetrics {
  requestsTotal: number;
  analyzeMealTotal: number;
  analyzeMealSuccess: number;
  analyzeMealFallback: number;
  analyzeMealErrors: number;
  unhandledErrors: number;
}

export class AppError extends Error {
  readonly statusCode: number;
  readonly code: string;

  constructor(
    message: string,
    {
      statusCode = 500,
      code = "INTERNAL_ERROR",
    }: { statusCode?: number; code?: string } = {}
  ) {
    super(message);
    this.name = "AppError";
    this.statusCode = statusCode;
    this.code = code;
  }
}

export class ValidationError extends AppError {
  constructor(message: string) {
    super(message, { statusCode: 400, code: "VALIDATION_ERROR" });
    this.name = "ValidationError";
  }
}

export class UpstreamTimeoutError extends AppError {
  constructor(message: string) {
    super(message, { statusCode: 504, code: "UPSTREAM_TIMEOUT" });
    this.name = "UpstreamTimeoutError";
  }
}

function getRequestId(res: Response): string | undefined {
  return typeof res.locals?.requestId === "string"
    ? res.locals.requestId
    : undefined;
}

export function notFoundHandler(req: Request, res: Response): void {
  const requestId = getRequestId(res);
  res.status(404).json({
    success: false,
    error: `Route not found: ${req.method} ${req.path}`,
    ...(requestId ? { requestId } : {}),
  });
}

export function createErrorHandler({
  metrics,
  logEvent,
}: {
  metrics: Pick<BackendMetrics, "analyzeMealErrors" | "unhandledErrors">;
  logEvent: LogEventFn;
}): ErrorRequestHandler {
  return (err, req, res, _next) => {
    const requestId = getRequestId(res);

    if (err instanceof multer.MulterError) {
      metrics.analyzeMealErrors += 1;
      const status = err.code === "LIMIT_FILE_SIZE" ? 413 : 400;
      const message =
        err.code === "LIMIT_FILE_SIZE"
          ? "Uploaded image exceeds the maximum allowed size."
          : err.message;
      logEvent("warn", "multer_upload_rejected", {
        requestId,
        code: err.code,
        path: req.path,
        status,
      });
      res.status(status).json({
        success: false,
        error: message,
        ...(requestId ? { requestId } : {}),
      });
      return;
    }

    if (err instanceof SyntaxError && "body" in err) {
      logEvent("warn", "invalid_json_body", { requestId, path: req.path });
      res.status(400).json({
        success: false,
        error: "Invalid JSON request body.",
        ...(requestId ? { requestId } : {}),
      });
      return;
    }

    if (err instanceof AppError) {
      logEvent("warn", "app_error", {
        requestId,
        code: err.code,
        status: err.statusCode,
        path: req.path,
        error: err.message,
      });
      res.status(err.statusCode).json({
        success: false,
        error: err.message,
        code: err.code,
        ...(requestId ? { requestId } : {}),
      });
      return;
    }

    metrics.unhandledErrors += 1;
    logEvent("error", "unhandled_request_error", {
      requestId,
      method: req.method,
      path: req.path,
      error: err instanceof Error ? err.message : "Unknown error",
    });
    res.status(500).json({
      success: false,
      error: "Internal server error.",
      ...(requestId ? { requestId } : {}),
    });
  };
}
