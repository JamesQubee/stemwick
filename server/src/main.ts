import { existsSync } from "node:fs";
import path from "node:path";
import { serve } from "@hono/node-server";
import { serveStatic } from "@hono/node-server/serve-static";
import { makeApp } from "./app.ts";
import { db } from "./db.ts";
import { wire } from "./wiring.ts";

const ctx = wire(db());
const app = makeApp(ctx);
const web = path.relative(process.cwd(), path.join(import.meta.dirname, "../../mobile/build/web"));
if (existsSync(web)) {
  app.use("*", serveStatic({ root: web }));
  app.get("*", serveStatic({ root: web, path: "index.html" }));
}
const port = Number(process.env.PORT ?? 11211);
serve({ fetch: app.fetch, port, hostname: process.env.HOST ?? "127.0.0.1" }, () => {
  console.log(`Stemwick API on ${port}; Stripe ${ctx.stripeSimulated ? "simulated (no key)" : "test mode"}`);
});
