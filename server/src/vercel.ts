// The same app as main.ts, as a Vercel function.
import { getRequestListener } from "@hono/node-server";
import { makeApp } from "./app.ts";
import { db } from "./db.ts";
import { wire } from "./wiring.ts";

export default getRequestListener(makeApp(wire(db())).fetch);
