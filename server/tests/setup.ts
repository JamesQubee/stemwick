import { migrate } from "../scripts/migrate.ts";
import { connect } from "../src/db.ts";

/** Starts every run from an empty database, built by the same migrations as production. */
export default async function setup() {
  const url = process.env.TEST_DATABASE_URL ?? "postgres://postgres@127.0.0.1:11214/stemwick_test";
  if (!/_test$/.test(new URL(url).pathname)) throw new Error("The test database must be called *_test: it is wiped.");
  const sql = connect(url, 1);
  await sql.unsafe("drop schema if exists auth cascade; drop schema public cascade; create schema public; grant usage on schema public to public;");
  await migrate(sql);
  await sql.end();
}
