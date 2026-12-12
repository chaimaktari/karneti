-- Balance right after each entry: lets an idempotent replay return the original result
-- and gives history/receipts an exact running balance without recomputation.
ALTER TABLE ledger_entries ADD COLUMN balance_after numeric(18,3) NOT NULL DEFAULT 0 CHECK (balance_after >= 0);
ALTER TABLE ledger_entries ALTER COLUMN balance_after DROP DEFAULT;
