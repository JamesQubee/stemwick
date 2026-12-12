// Local Postgres 17 for development and the concurrency tests, without Docker
// or an installer (Windows only).
//
// Uses the binaries shipped in @embedded-postgres/windows-x64 and drives them
// with initdb and pg_ctl. pg_ctl starts the server with a restricted token,
// which is what lets it run from an elevated Windows shell.
//
//   node scripts/db.ts start   create the cluster on first run, start it, create databases
//   node scripts/db.ts stop
//   node scripts/db.ts status
//
// On macOS/Linux, point DATABASE_URL at any Postgres 15+ instead, or leave it
// unset to use the embedded PGlite database.
import { spawn, spawnSync } from "node:child_process";
import { existsSync, mkdirSync } from "node:fs";
import { createRequire } from "node:module";
import path from "node:path";
import postgres from "postgres";

const require = createRequire(import.meta.url);
const port = Number(process.env.PGPORT ?? 11214);
const root = path.resolve(".tmp");
const dataDir = path.join(root, "pg");
const logFile = path.join(root, "pg.log");
const databases = ["stemwick", "stemwick_test"];

function binDir(): string {
  if (process.platform !== "win32") {
    throw new Error("scripts/db.ts drives the Windows binaries. On macOS/Linux point DATABASE_URL at any Postgres 15+.");
  }
  // The package exports only its JS entry (dist/index.js); the binaries sit next to it.
  const entry = require.resolve("@embedded-postgres/windows-x64");
  return path.join(path.dirname(entry), "..", "native", "bin");
}

const bin = (name: string) => path.join(binDir(), `${name}.exe`);

function isRunning(): boolean {
  return spawnSync(bin("pg_ctl"), ["-D", dataDir, "status"], { encoding: "utf8" }).status === 0;
}

const admin = () => postgres({ host: "127.0.0.1", port, user: "postgres", database: "postgres", max: 1, connect_timeout: 3 });

async function waitForServer(timeoutMs = 30_000): Promise<void> {
  const started = Date.now();
  for (;;) {
    const client = admin();
    try {
      await client`select 1`;
      await client.end();
      return;
    } catch (error) {
      await client.end({ timeout: 0 });
      if (Date.now() - started > timeoutMs) throw error;
      await new Promise((r) => setTimeout(r, 300));
    }
  }
}

async function ensureDatabases(): Promise<void> {
  const client = admin();
  for (const name of databases) {
    const [found] = await client`select 1 from pg_database where datname = ${name}`;
    if (!found) {
      await client.unsafe(`create database ${name}`);
      console.log(`Created database ${name}.`);
    }
  }
  await client.end();
}

async function start(): Promise<void> {
  if (!existsSync(path.join(dataDir, "PG_VERSION"))) {
    mkdirSync(dataDir, { recursive: true });
    console.log(`Initialising a new cluster in ${dataDir} ...`);
    const r = spawnSync(bin("initdb"), ["-D", dataDir, "-U", "postgres", "-A", "trust", "-E", "UTF8", "--no-locale"], { stdio: "inherit" });
    if (r.status !== 0) throw new Error("initdb failed");
  }
  if (isRunning()) {
    console.log(`Postgres already running on 127.0.0.1:${port}.`);
  } else {
    // Detached with ignored stdio: pg_ctl's child keeps the handles open
    // otherwise, and the calling shell would wait forever.
    const child = spawn(bin("pg_ctl"), ["-D", dataDir, "-l", logFile, "-o", `-p ${port} -h 127.0.0.1 -c max_connections=200`, "start"], {
      detached: true,
      stdio: "ignore",
      windowsHide: true,
    });
    child.unref();
    await waitForServer();
    console.log(`Postgres started on 127.0.0.1:${port} (log: ${logFile}).`);
  }
  await ensureDatabases();
}

function stop(): void {
  if (!isRunning()) {
    console.log("Postgres is not running.");
    return;
  }
  spawnSync(bin("pg_ctl"), ["-D", dataDir, "-m", "fast", "stop"], { stdio: "inherit" });
}

const command = process.argv[2] ?? "status";
if (command === "start") {
  start().then(
    () => process.exit(0),
    (error) => {
      console.error(error);
      process.exit(1);
    },
  );
} else if (command === "stop") {
  stop();
} else {
  console.log(isRunning() ? `running on 127.0.0.1:${port}` : "stopped");
}
