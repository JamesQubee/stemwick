const env = process.env;

function keyOf(name: string, prefix: RegExp): string | undefined {
  const value = env[name]?.trim();
  if (!value) return undefined;
  // A demo must never be able to take real money.
  if (!prefix.test(value)) throw new Error(`${name} is not a test key; refusing to start.`);
  return value;
}

export const config = {
  databaseUrl: env.DATABASE_URL ?? env.POSTGRES_URL ?? "postgres://postgres@127.0.0.1:11214/stemwick",
  /** Where the outside world reaches this server; used in links and QR codes. */
  publicUrl: env.PUBLIC_URL ?? (env.VERCEL_PROJECT_PRODUCTION_URL ? `https://${env.VERCEL_PROJECT_PRODUCTION_URL}` : "http://127.0.0.1:11211"),
  appSecret: env.APP_SECRET ?? "local-development-only",
  stripeSecret: keyOf("STRIPE_SECRET_KEY", /^(sk|rk)_test_/),
  stripePublishable: keyOf("STRIPE_PUBLISHABLE_KEY", /^pk_test_/),
  stripeWebhookSecret: env.STRIPE_WEBHOOK_SECRET,
  supabaseUrl: env.SUPABASE_URL,
  supabaseKey: env.SUPABASE_PUBLISHABLE_KEY ?? env.SUPABASE_ANON_KEY,
  cronSecret: env.CRON_SECRET,
  serverless: Boolean(env.VERCEL),
  lab: env.PAYMENT_LAB !== "off",
};

if (config.serverless) {
  for (const name of ["APP_SECRET", "CRON_SECRET"]) if (!env[name]) throw new Error(`${name} is required in production.`);
}
