import { defineConfig, devices } from "@playwright/test";

const webkit = process.env.RAVEN_BROWSER_ENGINE === "webkit";

export default defineConfig({
    testDir: ".",
    timeout: 45_000,
    webServer: process.env.RAVEN_PREVIEW_URL ? undefined : {
        command: "python3 -m http.server 8788 --bind 127.0.0.1 --directory ../../.raven/universal-todo",
        url: "http://127.0.0.1:8788/",
    },
    use: {
        baseURL: process.env.RAVEN_PREVIEW_URL ?? "http://127.0.0.1:8788/",
        channel: webkit ? undefined : process.env.RAVEN_CHROME_CHANNEL,
    },
    projects: [
        { name: "desktop", use: { ...devices[webkit ? "Desktop Safari" : "Desktop Chrome"] } },
        { name: "narrow-touch", use: { ...devices[webkit ? "iPhone 15" : "Pixel 7"], viewport: { width: 390, height: 667 } } },
    ],
});
