-- Who may read what. Clients can only read, and only their own rows; every change of money goes
-- through the server. There is deliberately not a single insert/update/delete policy here.

alter table profiles enable row level security;
alter table catalog_items enable row level security;
alter table prices enable row level security;
alter table orders enable row level security;
alter table payments enable row level security;
alter table refunds enable row level security;
alter table payment_events enable row level security;
alter table webhook_inbox enable row level security;
alter table ledger_entries enable row level security;
alter table ledger_lines enable row level security;
alter table subscriptions enable row level security;
alter table subscription_invoices enable row level security;
alter table class_sessions enable row level security;
alter table seats enable row level security;
alter table lab_faults enable row level security;
alter table lab_runs enable row level security;
alter table usage_limits enable row level security;

create policy anyone_reads_catalog on catalog_items for select to anon, authenticated using (true);
create policy anyone_reads_prices on prices for select to anon, authenticated using (true);

create policy own_profile on profiles for select to authenticated using (user_id = (select auth.uid()));
create policy own_orders on orders for select to authenticated using (user_id = (select auth.uid()));
create policy own_payments on payments for select to authenticated using (user_id = (select auth.uid()));
create policy own_refunds on refunds for select to authenticated using (user_id = (select auth.uid()));
create policy own_events on payment_events for select to authenticated using (user_id = (select auth.uid()));
create policy own_subscriptions on subscriptions for select to authenticated using (user_id = (select auth.uid()));
create policy own_invoices on subscription_invoices for select to authenticated using (user_id = (select auth.uid()));
create policy own_sessions on class_sessions for select to authenticated using (user_id = (select auth.uid()));
create policy own_seats on seats for select to authenticated using (user_id = (select auth.uid()));

grant select on catalog_items, prices to anon, authenticated;
grant select on profiles, orders, payments, refunds, payment_events, subscriptions, subscription_invoices,
  class_sessions, seats to authenticated;

-- The app asks for changes itself. A client that prefers Supabase Realtime gets the same rows pushed,
-- filtered by the policies above.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table payments, payment_events;
  end if;
end $$;
