import fs from "fs";
import http from "http";
import os from "os";
import path from "path";

import { createApp } from "../server.js";

export interface TestServerHandle {
  baseUrl: string;
  uploadDir: string;
  close(): Promise<void>;
}

export async function startTestServer(
  options: {
    env?: Record<string, string | undefined>;
    fetchImpl?: typeof fetch;
    maxUploadBytes?: number;
  } = {}
): Promise<TestServerHandle> {
  const uploadDir = fs.mkdtempSync(path.join(os.tmpdir(), "health-uploads-"));
  const app = createApp({
    uploadDir,
    env: { LOG_LEVEL: "silent", ...options.env },
    fetchImpl: options.fetchImpl,
    maxUploadBytes: options.maxUploadBytes,
  });
  const server = http.createServer(app);
  await new Promise<void>((resolve) =>
    server.listen(0, "127.0.0.1", () => resolve())
  );
  const address = server.address();
  if (!address || typeof address === "string") {
    throw new Error("Expected numeric server port");
  }
  const baseUrl = `http://127.0.0.1:${address.port}`;
  return {
    baseUrl,
    uploadDir,
    async close() {
      await new Promise<void>((resolve) => server.close(() => resolve()));
      fs.rmSync(uploadDir, { recursive: true, force: true });
    },
  };
}
