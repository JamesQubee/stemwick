import postgres from "postgres";
import { config } from "./env.ts";

type Types = { bigint: number };
export type Sql = postgres.Sql<Types>;
export type Tx = postgres.TransactionSql<Types>;
/** Either the pool or an open transaction. */
export type Db = Sql | Tx;

export function connect(url = config.databaseUrl, max = config.serverless ? 4 : 10): Sql {
  return postgres(url, {
    max,
    idle_timeout: 20,
    // Transaction-mode poolers (Supabase, Neon) cannot keep prepared statements.
    prepare: !config.serverless,
    onnotice: () => {},
    types: {
      // Amounts and ids here stay far below 2^53.
      bigint: {
        to: 20,
        from: [20],
        serialize: (v: number) => String(v),
        parse: (v: string) => {
          const n = Number(v);
          if (!Number.isSafeInteger(n)) throw new Error(`bigint out of range: ${v}`);
          return n;
        },
      },
    },
  }) as unknown as Sql;
}

let pool: Sql | undefined;
export const db = (): Sql => (pool ??= connect());
