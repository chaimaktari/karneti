-- P10: voice pipeline bookkeeping (additive). States keep their V2 names:
-- UPLOADED = queued, TRANSCRIBING = processing, TRANSCRIBED = ready, FAILED, QUOTA_EXCEEDED.
ALTER TABLE voice_notes ADD COLUMN error_code text;
ALTER TABLE voice_notes ADD COLUMN provider_request_id text;
ALTER TABLE voice_notes ADD COLUMN billed_ms int;
ALTER TABLE voice_notes ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();
CREATE INDEX voice_notes_business_created_idx ON voice_notes (business_id, created_at);
