-- Run after a restore (docs/OPERATIONS.md) or at any time: every query must return 0 rows.
-- 1. Stored balance = sum of the append-only ledger.
select 'balance_mismatch' as problem, a.business_id, a.customer_id
from customer_accounts a
left join (select business_id, customer_id, sum(delta) s from ledger_entries group by 1, 2) l
  on l.business_id = a.business_id and l.customer_id = a.customer_id
where a.balance <> coalesce(l.s, 0)
union all
-- 2. Never negative, scale 3.
select 'negative_or_scale', business_id, customer_id from customer_accounts
where balance < 0 or balance <> round(balance, 3)
union all
-- 3. Each reversal points at a credit of the same business and customer.
select 'bad_reversal', r.business_id, r.customer_id
from ledger_entries r join ledger_entries o on o.id = r.original_entry_id
where r.type = 'REVERSAL' and (o.type <> 'CREDIT' or o.business_id <> r.business_id or o.customer_id <> r.customer_id)
union all
-- 4. balance_after chain matches running sum per customer (ledger order).
select 'balance_after_chain', business_id, customer_id from (
  select business_id, customer_id, balance_after,
         sum(delta) over (partition by business_id, customer_id order by seq) running
  from ledger_entries) x
where balance_after is not null and balance_after <> running
