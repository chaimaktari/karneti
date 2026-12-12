-- Normalized search key (accents, Arabic letter variants, Arabizi skeleton), computed by the app.
ALTER TABLE customers ADD COLUMN search_key text NOT NULL DEFAULT '';
ALTER TABLE customers ADD COLUMN sort_key text NOT NULL DEFAULT '';
ALTER TABLE customers ADD COLUMN request_hash text NOT NULL DEFAULT '';
ALTER TABLE customers ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();
DROP INDEX customers_business_name_idx;
CREATE INDEX customers_business_sort_idx ON customers (business_id, sort_key, id) WHERE archived_at IS NULL;
