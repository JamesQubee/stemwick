// Applies supabase/migrations/*.sql in order, each in one transaction. On a plain Postgres it first
// adds what Supabase would provide. Safe to run again.
import { readFileSync, readdirSync } from "node:fs";
import path from "node:path";
import { connect, type Sql } from "../src/db.ts";

const here = import.meta.dirname;
const folder = path.join(here, "../../supabase/migrations");

export async function migrate(sql: Sql): Promise<string[]> {
  const done: string[] = [];
  const [auth] = await sql`select to_regprocedure('auth.uid()') as fn`;
  if (!auth?.fn) await sql.unsafe(readFileSync(path.join(here, "local-auth.sql"), "utf8"));
  await sql`create table if not exists schema_migrations (name text primary key, at timestamptz not null default now())`;
  await sql`alter table schema_migrations enable row level security`;
  for (const name of readdirSync(folder).filter((f) => f.endsWith(".sql")).sort()) {
    const [seen] = await sql`select 1 from schema_migrations where name = ${name}`;
    if (seen) continue;
    await sql.begin(async (tx) => {
      await tx.unsafe(readFileSync(path.join(folder, name), "utf8"));
      await tx`insert into schema_migrations (name) values (${name})`;
    });
    done.push(name);
  }
  return done;
}

if (import.meta.main) {
  const sql = connect(process.env.DATABASE_URL_UNPOOLED ?? undefined, 1);
  const done = await migrate(sql);
  console.log(done.length ? `applied: ${done.join(", ")}` : "up to date");
  await sql.end();
}
