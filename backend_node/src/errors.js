// @ts-check
import multer from "multer";

export class AppError extends Error {
  /**
   * @param {string} message
   * @param {{ statusCode?: number; code?: string }} [options]
   */
  constructor(message, { statusCode = 500, code = "INTERNAL_ERROR" } = {}) {
    super(message);
    this.name = "AppError";
    this.statusCode = statusCode;
    this.code = code;
  }
}

export class ValidationError extends AppError {
  /** @param {string} message */
  constructor(message) {
    super(message, { statusCode: 400, code: "VALIDATION_ERROR" });
    this.name = "ValidationError";
  }
}

export class UpstreamTimeoutError extends AppError {
  /** @param {string} message */
  constructor(message) {
    super(message, { statusCode: 504, code: "UPSTREAM_TIMEOUT" });
    this.name = "UpstreamTimeoutError";
  }
}

/**
 * @param {import("express").Request} req
 * @param {import("express").Response} res
 */
export function notFoundHandler(req, res) {
  res.status(404).json({
    success: false,
    error: `Route not found: ${req.method} ${req.path}`,
  });
}

/**
 * Builds centralized Express error middleware.
 * @param {{
 *   metrics: { analyzeMealErrors: number; unhandledErrors: number };
 *   logEvent: (level: string, message: string, meta?: Record<string, unknown>) => void;
 * }} deps
 * @returns {import("express").ErrorRequestHandler}
 */
export function createErrorHandler({ metrics, logEvent }) {
  return (err, req, res, _next) => {
    if (err instanceof multer.MulterError) {
      metrics.analyzeMealErrors += 1;
      const status = err.code === "LIMIT_FILE_SIZE" ? 413 : 400;
      const message =
        err.code === "LIMIT_FILE_SIZE"
          ? "Uploaded image exceeds the maximum allowed size."
          : err.message;
      logEvent("warn", "multer_upload_rejected", {
        code: err.code,
        path: req.path,
        status,
      });
      res.status(status).json({ success: false, error: message });
      return;
    }

    if (err instanceof SyntaxError && "body" in err) {
      logEvent("warn", "invalid_json_body", { path: req.path });
      res.status(400).json({
        success: false,
        error: "Invalid JSON request body.",
      });
      return;
    }

    if (err instanceof AppError) {
      logEvent("warn", "app_error", {
        code: err.code,
        status: err.statusCode,
        path: req.path,
        error: err.message,
      });
      res.status(err.statusCode).json({
        success: false,
        error: err.message,
        code: err.code,
      });
      return;
    }

    metrics.unhandledErrors += 1;
    logEvent("error", "unhandled_request_error", {
      method: req.method,
      path: req.path,
      error: err instanceof Error ? err.message : "Unknown error",
    });
    res.status(500).json({
      success: false,
      error: "Internal server error.",
    });
  };
}
