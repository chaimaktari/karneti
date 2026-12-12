-- Business is created at signup (atomic OWNER); onboarding (P04) sets trade/language.
ALTER TABLE businesses ALTER COLUMN trade SET DEFAULT 'OTHER';
ALTER TABLE businesses ADD COLUMN onboarded_at timestamptz;
