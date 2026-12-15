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
  app.listen(Number(PORT), "0.0.0.0", () => {
    logEvent("info", "Node Express backend listening", { port: PORT });
  });
}
