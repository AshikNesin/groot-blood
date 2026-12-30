import path from "node:path";
import { fileURLToPath } from "node:url";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
import { defineConfig } from "vite";
import { SERVER_ROUTES, grootAliases, precompress } from "./vite.groot";

const root = path.dirname(fileURLToPath(import.meta.url));
const outDir = path.resolve(root, "dist");
// The app (make run) the dev server proxies API routes to.
const backend = process.env.APP_URL ?? "http://localhost:3000";

export default defineConfig({
  plugins: [react(), tailwindcss(), precompress()],
  resolve: {
    alias: grootAliases(root),
  },
  build: {
    outDir,
    emptyOutDir: true,
    // The main chunk is mostly the groot kit (Radix, motion, react-query, zod),
    // the same as in groot itself; pages are split per route.
    chunkSizeWarningLimit: 700,
    rollupOptions: {
      output: {
        manualChunks(id) {
          if (
            /node_modules\/(react|react-dom|react-router|react-router-dom|scheduler)\//.test(id)
          ) {
            return "react-vendor";
          }
        },
      },
    },
  },
  server: {
    port: 5173,
    // Everything that is not the SPA goes to the app. changeOrigin stays false so
    // the app sees the browser's Host and its same-origin check passes.
    proxy: Object.fromEntries(
      SERVER_ROUTES.map((p) => [p, { target: backend }]),
    ),
  },
});
