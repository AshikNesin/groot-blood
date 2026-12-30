// the vendored groot UI's import aliases and the
// routes the Vite dev server hands to the app. web/vite.config.ts
// uses both; keep the app's own settings there.
import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import { brotliCompressSync, constants, gzipSync } from "node:zlib";
import type { Alias, Plugin } from "vite";

export function grootAliases(root: string): Alias[] {
  const v = (p: string) => path.resolve(root, "vendor/groot", p);
  return [
    { find: "@groot/ui", replacement: v("ui/src") },
    { find: "@groot/shell", replacement: v("shell/src") },
    { find: /^@groot\/jobs\/client$/, replacement: v("jobs/src/client/index.ts") },
    { find: "@groot/jobs", replacement: v("jobs/src") },
    { find: "@groot/core", replacement: v("core/src") },
    { find: "@", replacement: path.resolve(root, "src") },
  ];
}

/** Paths the app answers: the API, probes, MCP and OAuth. */
export const SERVER_ROUTES = ["/api", "/health", "/ready", "/mcp", "/oauth", "/.well-known"];

/**
 * Stores the built text files under assets/ compressed too (app.js.br and
 * app.js.gz beside app.js). groot/core/spa.blood sends those bytes to a
 * browser that accepts them, so the app compresses nothing per request.
 * Fonts and images are compressed already and stay as they are.
 */
export function precompress(): Plugin {
  const text = /\.(js|css|svg|json|txt)$/;
  let assets = "";
  return {
    name: "groot-precompress",
    apply: "build",
    configResolved(config) {
      assets = path.resolve(config.root, config.build.outDir, config.build.assetsDir);
    },
    closeBundle() {
      for (const name of readdirSync(assets)) {
        if (!text.test(name)) continue;
        const file = path.join(assets, name);
        const raw = readFileSync(file);
        writeFileSync(`${file}.gz`, gzipSync(raw, { level: 9 }));
        writeFileSync(
          `${file}.br`,
          brotliCompressSync(raw, {
            params: {
              [constants.BROTLI_PARAM_QUALITY]: constants.BROTLI_MAX_QUALITY,
              [constants.BROTLI_PARAM_SIZE_HINT]: raw.length,
            },
          }),
        );
      }
    },
  };
}
