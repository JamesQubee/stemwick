// Builds the folder that Vercel deploys as it is (Build Output API v3): the server as one function
// in Frankfurt, the Flutter web build as static files.
//
//   pnpm bundle                     only the function
//   pnpm bundle --web ../mobile/build/web
import { cpSync, existsSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import path from "node:path";
import { build } from "esbuild";

const root = path.join(import.meta.dirname, "..");
const out = path.join(root, "dist/output");
const fn = path.join(out, "functions/api.func");
rmSync(out, { recursive: true, force: true });
mkdirSync(fn, { recursive: true });

const result = await build({
  entryPoints: [path.join(root, "src/vercel.ts")],
  outfile: path.join(fn, "index.mjs"),
  bundle: true,
  platform: "node",
  target: "node24",
  format: "esm",
  minifySyntax: true,
  metafile: true,
  // Some packages still call require() for Node's own modules.
  banner: { js: "import { createRequire as __cr } from 'node:module'; const require = __cr(import.meta.url);" },
});
const json = (file: string, data: unknown) => writeFileSync(path.join(out, file), JSON.stringify(data, null, 2));
json("functions/api.func/.vc-config.json", {
  runtime: "nodejs24.x",
  handler: "index.mjs",
  launcherType: "Nodejs",
  shouldAddHelpers: false,
  regions: ["fra1"],
  maxDuration: 30,
});

const policy = [
  "default-src 'self'",
  "script-src 'self' 'wasm-unsafe-eval' https://js.stripe.com",
  "style-src 'self' 'unsafe-inline'",
  "img-src 'self' data: blob: https://*.stripe.com",
  "font-src 'self' data:",
  "connect-src 'self' blob: https://api.stripe.com https://js.stripe.com https://*.supabase.co",
  "frame-src https://js.stripe.com https://hooks.stripe.com",
  "worker-src 'self' blob:",
  "frame-ancestors 'self'",
  "base-uri 'self'",
].join("; ");
const always = {
  "x-content-type-options": "nosniff",
  "referrer-policy": "strict-origin-when-cross-origin",
  "strict-transport-security": "max-age=63072000",
};
json("config.json", {
  version: 3,
  routes: [
    { src: "/(api|bank)/.*", dest: "/api", headers: always },
    { src: "/(assets|canvaskit)/.*", headers: { "cache-control": "public, max-age=86400" }, continue: true },
    { src: "/.*", headers: { ...always, "content-security-policy": policy }, continue: true },
    { handle: "filesystem" },
    { src: "/.*", dest: "/index.html" },
  ],
  crons: [{ path: "/api/cron/sweep", schedule: "0 5 * * *" }],
});

const at = process.argv.indexOf("--web");
const web = at < 0 ? undefined : process.argv[at + 1];
mkdirSync(path.join(out, "static"), { recursive: true });
if (web) {
  if (!existsSync(path.join(web, "index.html"))) throw new Error(`no web build in ${web}`);
  cpSync(web, path.join(out, "static"), { recursive: true });
}
const size = Object.values(result.metafile.outputs).reduce((n, o) => n + o.bytes, 0);
console.log(`function ${(size / 1024).toFixed(0)} KB${web ? ", web build copied" : ""} → ${out}`);
