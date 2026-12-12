-- What sweep() needs to find work that a crash or a lost message left unfinished.

alter table refunds add column item text;
alter table refunds add column tried_at timestamptz not null default now();
create index refunds_pending on refunds (tried_at) where state = 'pending';

alter table subscriptions add column checked_at timestamptz;

-- The billing simulator keeps its bills, so that the shop can compare its own list with them.
create table sim_bills (
  id text primary key,
  subscription text not null references sim_subscriptions (ref),
  first boolean not null,
  amount bigint not null,
  paid boolean not null,
  attempts int not null,
  at timestamptz not null
);
create index sim_bills_subscription on sim_bills (subscription);
alter table sim_bills enable row level security;
alter table sim_subscriptions drop column renewals_paid;

-- Never used.
drop table profiles;
alter table ledger_entries drop constraint ledger_entries_kind_check;
alter table ledger_entries add constraint ledger_entries_kind_check check (kind in ('charge', 'refund', 'invoice'));
alter table subscription_invoices drop constraint subscription_invoices_status_check;
alter table subscription_invoices add constraint subscription_invoices_status_check check (status in ('paid', 'failed'));
