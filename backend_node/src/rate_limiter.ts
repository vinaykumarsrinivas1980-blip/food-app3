import type { RequestHandler } from "express";

interface RateBucket {
  count: number;
  resetAt: number;
}

export function createRateLimiter({
  windowMs,
  maxRequests,
}: {
  windowMs: number;
  maxRequests: number;
}): RequestHandler {
  const buckets = new Map<string, RateBucket>();

  return (req, res, next) => {
    const now = Date.now();
    const key = req.ip || req.socket?.remoteAddress || "unknown";
    const existing = buckets.get(key);

    if (!existing || now >= existing.resetAt) {
      buckets.set(key, { count: 1, resetAt: now + windowMs });
      res.setHeader("X-RateLimit-Limit", String(maxRequests));
      res.setHeader(
        "X-RateLimit-Remaining",
        String(Math.max(0, maxRequests - 1))
      );
      next();
      return;
    }

    if (existing.count >= maxRequests) {
      const retryAfterSec = Math.max(
        1,
        Math.ceil((existing.resetAt - now) / 1000)
      );
      res.setHeader("Retry-After", String(retryAfterSec));
      res.setHeader("X-RateLimit-Limit", String(maxRequests));
      res.setHeader("X-RateLimit-Remaining", "0");
      res.status(429).json({
        success: false,
        error: "Too many meal analysis requests. Please try again shortly.",
        ...(typeof res.locals?.requestId === "string"
          ? { requestId: res.locals.requestId }
          : {}),
      });
      return;
    }

    existing.count += 1;
    res.setHeader("X-RateLimit-Limit", String(maxRequests));
    res.setHeader(
      "X-RateLimit-Remaining",
      String(Math.max(0, maxRequests - existing.count))
    );
    next();
  };
}
