import { defineConfig, devices } from '@playwright/test';
import { loadLocalEnv } from './tests/support/load-env.mjs';

loadLocalEnv();

const appUrl = process.env.APP_URL ?? 'http://127.0.0.1:4173';
const backendUrl = process.env.BACKEND_URL ?? 'http://127.0.0.1:3000';

export default defineConfig({
  testDir: './tests/playwright',
  timeout: process.env.CI ? 90_000 : 30_000,
  expect: {
    timeout: process.env.CI ? 25_000 : 5_000,
  },
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  workers: process.env.CI ? 1 : undefined,
  reporter: [['list'], ['html', { open: 'never' }]],
  use: {
    baseURL: appUrl,
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    ...(process.platform === 'linux'
      ? {
          launchOptions: {
            args: [
              '--disable-gpu-sandbox',
              '--use-gl=angle',
              '--use-angle=swiftshader',
              '--enable-webgl',
              '--ignore-gpu-blocklist',
            ],
          },
        }
      : {}),
  },
  projects: [
    {
      name: 'chromium',
      use: { ...devices['Desktop Chrome'] },
    },
  ],
  webServer: [
    {
      command: 'node tests/support/serve-web.mjs --port 4173',
      url: appUrl,
      reuseExistingServer: !process.env.CI,
      timeout: 30_000,
    },
    {
      command: 'npm run build && node dist/server.js',
      cwd: './backend_node',
      url: backendUrl,
      reuseExistingServer: !process.env.CI,
      timeout: 30_000,
      env: {
        PORT: '3000',
      },
    },
  ],
});
