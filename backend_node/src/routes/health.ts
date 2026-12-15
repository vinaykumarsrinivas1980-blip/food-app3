import type { Express } from "express";
import type { BackendEnv } from "../config.js";
import type { BackendMetrics } from "../errors.js";
import { emptyQuerySchema, validateRequest } from "../schemas.js";

export function registerHealthRoutes(
  app: Express,
  {
    startedAt,
    parsedEnv,
    metrics,
  }: {
    startedAt: number;
    parsedEnv: BackendEnv;
    metrics: BackendMetrics;
  }
): void {
  const healthPayload = () => ({
    status: "healthy",
    service: "Indian Meal Nutrition Analyzer Node Backend",
    workspace: parsedEnv.ROBOFLOW_WORKSPACE,
    workflow_id: parsedEnv.ROBOFLOW_WORKFLOW_ID,
    uptimeSeconds: Math.floor((Date.now() - startedAt) / 1000),
    configured: {
      roboflow: Boolean(parsedEnv.ROBOFLOW_API_KEY),
      geminiFallback: Boolean(parsedEnv.GEMINI_API_KEY),
    },
  });

  const rejectQuery = validateRequest({ query: emptyQuerySchema });

  app.get("/", rejectQuery, (_req, res) => res.json(healthPayload()));
  app.get("/health", rejectQuery, (_req, res) => res.json(healthPayload()));
  app.get("/metrics", rejectQuery, (_req, res) => {
    res.json({
      uptimeSeconds: Math.floor((Date.now() - startedAt) / 1000),
      ...metrics,
    });
  });
}
