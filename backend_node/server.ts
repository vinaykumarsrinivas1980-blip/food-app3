import path from "path";
import { pathToFileURL } from "url";

import { createApp, logEvent, logger } from "./src/app.js";
import { runDirectGeminiVision } from "./src/gemini_vision.js";

export { createApp, logEvent, logger, runDirectGeminiVision };

const isDirectExecution =
  Boolean(process.argv[1]) &&
  import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href;

if (isDirectExecution) {
  const PORT = process.env.PORT || 3000;
  const app = createApp();
  const server = app.listen(Number(PORT), "0.0.0.0", () => {
    logEvent("info", "Node Express backend listening", { port: PORT });
  });

  let shuttingDown = false;
  const shutdown = (signal: NodeJS.Signals): void => {
    if (shuttingDown) return;
    shuttingDown = true;
    logEvent("info", "shutdown_initiated", { signal });
    const forceExitTimer = setTimeout(() => {
      logEvent("error", "shutdown_forced_timeout", { signal });
      process.exit(1);
    }, 10_000);
    forceExitTimer.unref();

    server.close((err) => {
      clearTimeout(forceExitTimer);
      if (err) {
        logEvent("error", "shutdown_server_close_error", {
          signal,
          error: err.message,
        });
        process.exit(1);
      }
      logEvent("info", "shutdown_complete", { signal });
      process.exit(0);
    });
  };

  process.on("SIGTERM", () => shutdown("SIGTERM"));
  process.on("SIGINT", () => shutdown("SIGINT"));

  process.on("unhandledRejection", (reason) => {
    logEvent("error", "unhandled_rejection", {
      error: reason instanceof Error ? reason.message : String(reason),
    });
  });

  process.on("uncaughtException", (err) => {
    logEvent("error", "uncaught_exception", {
      error: err.message,
      stack: err.stack,
    });
    process.exit(1);
  });
}
