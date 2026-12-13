// @ts-check

/**
 * Creates a lightweight per-IP fixed-window rate limiter middleware.
 * @param {{ windowMs: number; maxRequests: number }} options
 * @returns {import("express").RequestHandler}
 */
export function createRateLimiter({ windowMs, maxRequests }) {
  /** @type {Map<string, { count: number; resetAt: number }>} */
  const buckets = new Map();

  return (req, res, next) => {
    const now = Date.now();
    const key = req.ip || req.socket?.remoteAddress || "unknown";
    const existing = buckets.get(key);

    if (!existing || now >= existing.resetAt) {
      buckets.set(key, { count: 1, resetAt: now + windowMs });
      res.setHeader("X-RateLimit-Limit", String(maxRequests));
      res.setHeader("X-RateLimit-Remaining", String(Math.max(0, maxRequests - 1)));
      next();
      return;
    }

    if (existing.count >= maxRequests) {
      const retryAfterSec = Math.max(1, Math.ceil((existing.resetAt - now) / 1000));
      res.setHeader("Retry-After", String(retryAfterSec));
      res.setHeader("X-RateLimit-Limit", String(maxRequests));
      res.setHeader("X-RateLimit-Remaining", "0");
      res.status(429).json({
        success: false,
        error: "Too many meal analysis requests. Please try again shortly.",
      });
      return;
    }

    existing.count += 1;
    res.setHeader("X-RateLimit-Limit", String(maxRequests));
    res.setHeader("X-RateLimit-Remaining", String(Math.max(0, maxRequests - existing.count)));
    next();
  };
}
