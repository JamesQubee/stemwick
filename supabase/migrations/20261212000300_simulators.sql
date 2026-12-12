-- State of the payment simulators (SBP in the shape of YooKassa, VietQR in the shape of payOS, and a
-- stand-in for Stripe that the tests use). A real installation does not need this file.
create table sim_payments (
  ref text primary key,
  provider text not null,
  user_id uuid,
  request_key text not null,
  amount bigint not null,
  currency text not null,
  capture text not null default 'automatic',
  status text not null default 'pending',
  authorized bigint not null default 0,
  captured bigint not null default 0,
  refunded bigint not null default 0,
  code text,
  meta jsonb not null default '{}',
  created_at timestamptz not null default clock_timestamp(),
  expires_at timestamptz,
  attempt_at timestamptz not null default clock_timestamp(),
  unique (provider, request_key)
);
create table sim_refunds (
  ref text primary key,
  payment_ref text not null references sim_payments (ref),
  request_key text not null,
  amount bigint not null,
  unique (payment_ref, request_key)
);
create table sim_subscriptions (
  ref text primary key,
  amount bigint not null,
  currency text not null,
  every_weeks int not null,
  status text not null default 'incomplete',
  clock_at timestamptz not null,
  period_end timestamptz not null,
  skip_next boolean not null default false,
  card text not null default 'good',
  open_bill text,
  attempts int not null default 0,
  renewals_paid bigint not null default 0
);
alter table sim_payments enable row level security;
alter table sim_refunds enable row level security;
alter table sim_subscriptions enable row level security;
