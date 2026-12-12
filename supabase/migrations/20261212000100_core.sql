-- Stemwick core schema.
--
-- Money rules that the database itself enforces, whatever the server code does:
--   * one request key creates one payment                  (payments_request_key)
--   * one order is paid once                               (payments_one_per_order)
--   * a provider event is stored once                      (webhook_inbox_event)
--   * money movements balance to zero and are never edited (ledger triggers)
--   * a seat belongs to one person                         (seats primary key + conditional update)
--
-- Amounts are whole minor units (cents, kopecks). VND has no minor unit, so there 1 = 1 dong.

create type payment_state as enum (
  'created', 'requires_action', 'processing', 'authorized', 'paid',
  'partially_refunded', 'refunded', 'failed', 'canceled', 'expired'
);

create table profiles (
  user_id uuid primary key,
  region text not null default 'EU' check (region in ('EU', 'US', 'RU', 'VN')),
  locale text not null default 'ru' check (locale in ('ru', 'en')),
  stripe_customer_id text,
  created_at timestamptz not null default now()
);

create table catalog_items (
  id text primary key,
  kind text not null check (kind in ('stem', 'bouquet', 'extra', 'plan', 'class')),
  sort int not null default 0,
  data jsonb not null default '{}'
);

create table prices (
  item_id text not null references catalog_items (id) on delete cascade,
  currency text not null check (currency in ('EUR', 'USD', 'RUB', 'VND')),
  amount bigint not null check (amount >= 0),
  primary key (item_id, currency)
);

create sequence order_number start 1041;

create table orders (
  id uuid primary key default gen_random_uuid(),
  number bigint not null default nextval('order_number') unique,
  user_id uuid not null,
  kind text not null check (kind in ('shop', 'plan', 'class')),
  region text not null check (region in ('EU', 'US', 'RU', 'VN')),
  currency text not null,
  amount bigint not null check (amount > 0),
  status text not null default 'open' check (status in ('open', 'confirmed', 'canceled', 'refunded')),
  lines jsonb not null default '[]',
  detail jsonb not null default '{}',
  created_at timestamptz not null default now(),
  confirmed_at timestamptz
);
create index orders_user on orders (user_id, created_at desc);

create table payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references orders (id),
  user_id uuid not null,
  provider text not null check (provider in ('stripe', 'yookassa', 'payos')),
  method text not null,
  currency text not null,
  amount bigint not null check (amount > 0),
  capture text not null default 'automatic' check (capture in ('automatic', 'manual')),
  state payment_state not null default 'created',
  -- What is known for certain; state is derived from it (see server/src/payments/facts.ts).
  facts jsonb not null default '{}',
  request_key text not null,
  provider_ref text,
  action jsonb,
  error_code text,
  -- The customer paid, but the order was already paid or closed: the money goes straight back.
  surplus boolean not null default false,
  expires_at timestamptz,
  checked_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index payments_request_key on payments (user_id, request_key);
create unique index payments_provider_ref on payments (provider, provider_ref) where provider_ref is not null;
create unique index payments_one_per_order on payments (order_id)
  where state in ('authorized', 'paid', 'partially_refunded', 'refunded') and not surplus;
create index payments_order on payments (order_id);
create index payments_user on payments (user_id, created_at desc);

create table refunds (
  id uuid primary key default gen_random_uuid(),
  payment_id uuid not null references payments (id),
  user_id uuid not null,
  amount bigint not null check (amount > 0),
  reason text not null,
  request_key text not null,
  provider_ref text,
  state text not null default 'pending' check (state in ('pending', 'succeeded', 'failed')),
  created_at timestamptz not null default now(),
  unique (payment_id, request_key)
);

create table payment_events (
  id bigint generated always as identity primary key,
  user_id uuid not null,
  payment_id uuid references payments (id),
  order_id uuid references orders (id),
  at timestamptz not null default clock_timestamp(),
  source text not null check (source in ('app', 'server', 'provider', 'webhook', 'lab')),
  type text not null,
  from_state payment_state,
  to_state payment_state,
  detail jsonb not null default '{}'
);
create index payment_events_user on payment_events (user_id, id);
create index payment_events_payment on payment_events (payment_id, id);

create table webhook_inbox (
  id bigint generated always as identity primary key,
  provider text not null,
  event_id text not null,
  type text not null,
  provider_ref text,
  user_id uuid,
  payload jsonb not null,
  deliveries int not null default 1,
  received_at timestamptz not null default clock_timestamp(),
  process_after timestamptz not null default clock_timestamp(),
  processed_at timestamptz,
  attempts int not null default 0,
  outcome text
);
create unique index webhook_inbox_event on webhook_inbox (provider, event_id);
create index webhook_inbox_due on webhook_inbox (process_after) where processed_at is null;

-- Double-entry ledger: debits are positive, credits negative, every entry sums to zero.
create table ledger_entries (
  id bigint generated always as identity primary key,
  key text not null unique,
  user_id uuid not null,
  order_id uuid references orders (id),
  payment_id uuid references payments (id),
  kind text not null check (kind in ('charge', 'refund', 'hold', 'release', 'invoice')),
  at timestamptz not null default now()
);

create table ledger_lines (
  entry_id bigint not null references ledger_entries (id),
  account text not null,
  currency text not null,
  amount bigint not null check (amount <> 0)
);
create index ledger_lines_entry on ledger_lines (entry_id);

create function ledger_must_balance() returns trigger language plpgsql as $$
begin
  if exists (
    select 1 from ledger_lines where entry_id = new.entry_id group by currency having sum(amount) <> 0
  ) then
    raise exception 'ledger entry % does not balance', new.entry_id;
  end if;
  return null;
end $$;
create constraint trigger ledger_balanced after insert on ledger_lines
  deferrable initially deferred for each row execute function ledger_must_balance();

create function append_only() returns trigger language plpgsql as $$
begin
  raise exception '% is append-only', tg_table_name;
end $$;
create trigger ledger_entries_fixed before update on ledger_entries for each row execute function append_only();
create trigger ledger_lines_fixed before update on ledger_lines for each row execute function append_only();
create trigger payment_events_fixed before update on payment_events for each row execute function append_only();

-- Weekly flowers.
create table subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  order_id uuid not null unique references orders (id),
  size text not null check (size in ('s', 'm', 'l')),
  every_weeks int not null check (every_weeks in (1, 2, 4)),
  currency text not null,
  amount bigint not null,
  status text not null default 'incomplete'
    check (status in ('incomplete', 'active', 'past_due', 'paused', 'canceled')),
  provider_ref text unique,
  clock_ref text,
  clock_at timestamptz,
  period_end timestamptz,
  skip_next boolean not null default false,
  card_label text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table subscription_invoices (
  id text primary key,
  subscription_id uuid not null references subscriptions (id) on delete cascade,
  user_id uuid not null,
  amount bigint not null,
  currency text not null,
  status text not null check (status in ('open', 'paid', 'failed', 'skipped')),
  attempts int not null default 0,
  period_start timestamptz,
  paid_at timestamptz,
  at timestamptz not null default now()
);

-- Classes. Each visitor gets a private copy of the timetable, so visitors never take each other's seats.
create table class_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  item_id text not null references catalog_items (id),
  starts_at timestamptz not null,
  seats int not null check (seats between 1 and 16),
  unique (user_id, item_id, starts_at)
);

create table seats (
  session_id uuid not null references class_sessions (id) on delete cascade,
  seat int not null,
  user_id uuid not null,
  holder text,
  hold_until timestamptz,
  order_id uuid references orders (id),
  primary key (session_id, seat)
);

-- Payment lab: faults waiting to happen to one visitor, and recorded runs.
create table lab_faults (
  user_id uuid not null,
  kind text not null check (kind in ('delay_webhook', 'repeat_webhook', 'hold_webhook', 'drop_response', 'lose_webhook')),
  remaining int not null default 1,
  arg int not null default 0,
  primary key (user_id, kind)
);

create table lab_runs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  scenario text not null,
  step int not null default 0,
  due_at timestamptz not null default now(),
  state jsonb not null default '{}',
  checks jsonb,
  passed boolean,
  started_at timestamptz not null default now(),
  finished_at timestamptz
);
create index lab_runs_user on lab_runs (user_id, started_at desc);

create table usage_limits (
  bucket text not null,
  slot timestamptz not null,
  hits int not null default 0,
  primary key (bucket, slot)
);
