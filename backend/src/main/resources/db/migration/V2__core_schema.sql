-- Core schema (P02). Money is NUMERIC(18,3); every tenant row carries business_id
-- and child rows reference (business_id, id) so cross-tenant links are impossible.

CREATE TABLE users (
    id            uuid PRIMARY KEY,
    login         text NOT NULL UNIQUE,          -- normalized email or E.164 phone
    display_name  text NOT NULL CHECK (length(display_name) BETWEEN 1 AND 80),
    password_hash text NOT NULL,
    status        text NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'DISABLED')),
    created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE businesses (
    id            uuid PRIMARY KEY,
    owner_id      uuid NOT NULL REFERENCES users (id),
    trade         text NOT NULL CHECK (trade IN ('GROCERY', 'PRODUCE', 'CLOTHING', 'MECHANIC', 'HARDWARE', 'OTHER')),
    language      text NOT NULL DEFAULT 'fr' CHECK (language IN ('fr', 'ar')),
    currency      char(3) NOT NULL DEFAULT 'TND' CHECK (currency = 'TND'),
    limit_enabled boolean NOT NULL DEFAULT false,
    limit_amount  numeric(18,3) NOT NULL DEFAULT 100.000 CHECK (limit_amount > 0),
    version       bigint NOT NULL DEFAULT 0,
    created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX businesses_owner_idx ON businesses (owner_id);

CREATE TABLE memberships (
    user_id     uuid NOT NULL REFERENCES users (id),
    business_id uuid NOT NULL REFERENCES businesses (id),
    role        text NOT NULL DEFAULT 'OWNER' CHECK (role IN ('OWNER')),
    PRIMARY KEY (user_id, business_id)
);
CREATE INDEX memberships_business_idx ON memberships (business_id);

CREATE TABLE refresh_sessions (
    id          uuid PRIMARY KEY,
    user_id     uuid NOT NULL REFERENCES users (id),
    token_hash  text NOT NULL UNIQUE,
    family_id   uuid NOT NULL,                  -- rotation chain; reuse revokes the family
    device_id   text,
    expires_at  timestamptz NOT NULL,
    revoked_at  timestamptz,
    replaced_by uuid REFERENCES refresh_sessions (id),
    created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX refresh_sessions_user_idx ON refresh_sessions (user_id);
CREATE INDEX refresh_sessions_family_idx ON refresh_sessions (family_id);

CREATE TABLE reset_challenges (
    id         uuid PRIMARY KEY,
    user_id    uuid NOT NULL REFERENCES users (id),
    code_hash  text NOT NULL,
    attempts   int NOT NULL DEFAULT 0 CHECK (attempts >= 0),
    expires_at timestamptz NOT NULL,
    used_at    timestamptz,
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX reset_challenges_user_idx ON reset_challenges (user_id);

CREATE TABLE customers (
    id          uuid NOT NULL,
    business_id uuid NOT NULL REFERENCES businesses (id),
    name        text NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 80),
    phone       text CHECK (length(phone) <= 20),
    note        text CHECK (length(note) <= 500),
    version     bigint NOT NULL DEFAULT 0,
    created_at  timestamptz NOT NULL DEFAULT now(),
    archived_at timestamptz,
    PRIMARY KEY (id),
    UNIQUE (business_id, id)
);
CREATE INDEX customers_business_name_idx ON customers (business_id, lower(name)) WHERE archived_at IS NULL;

CREATE TABLE customer_accounts (
    business_id uuid NOT NULL,
    customer_id uuid NOT NULL PRIMARY KEY,
    balance     numeric(18,3) NOT NULL DEFAULT 0 CHECK (balance >= 0),
    version     bigint NOT NULL DEFAULT 0,
    updated_at  timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (business_id, customer_id) REFERENCES customers (business_id, id),
    UNIQUE (business_id, customer_id)
);

CREATE TABLE ledger_entries (
    id                  uuid NOT NULL PRIMARY KEY,
    seq                 bigint GENERATED ALWAYS AS IDENTITY UNIQUE,
    business_id         uuid NOT NULL,
    customer_id         uuid NOT NULL,
    type                text NOT NULL CHECK (type IN ('CREDIT', 'PAYMENT', 'REVERSAL')),
    amount              numeric(18,3) NOT NULL CHECK (amount > 0),
    delta               numeric(18,3) NOT NULL GENERATED ALWAYS AS
                            (CASE WHEN type = 'CREDIT' THEN amount ELSE -amount END) STORED,
    original_entry_id   uuid,
    client_operation_id uuid NOT NULL,
    request_hash        text NOT NULL,          -- idempotency: same UUID + other payload = conflict
    reason              text CHECK (length(reason) <= 300),
    note                text CHECK (length(note) <= 1000),
    occurred_at         timestamptz NOT NULL,   -- client clock, descriptive only
    recorded_at         timestamptz NOT NULL DEFAULT now(),
    actor_user_id       uuid NOT NULL REFERENCES users (id),
    device_id           text,
    FOREIGN KEY (business_id, customer_id) REFERENCES customers (business_id, id),
    UNIQUE (business_id, id),
    UNIQUE (business_id, client_operation_id),
    FOREIGN KEY (business_id, original_entry_id) REFERENCES ledger_entries (business_id, id),
    CHECK ((type = 'REVERSAL') = (original_entry_id IS NOT NULL)),
    CHECK (type <> 'REVERSAL' OR reason IS NOT NULL)
);
CREATE INDEX ledger_customer_seq_idx ON ledger_entries (business_id, customer_id, seq DESC);
CREATE UNIQUE INDEX ledger_one_reversal_idx ON ledger_entries (original_entry_id) WHERE type = 'REVERSAL';

-- Append-only ledger: corrections are REVERSAL rows, never UPDATE/DELETE.
CREATE FUNCTION ledger_append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'ledger_entries is append-only' USING ERRCODE = 'check_violation';
END $$;
CREATE TRIGGER ledger_no_update BEFORE UPDATE OR DELETE ON ledger_entries
    FOR EACH ROW EXECUTE FUNCTION ledger_append_only();
CREATE TRIGGER ledger_no_truncate BEFORE TRUNCATE ON ledger_entries
    FOR EACH STATEMENT EXECUTE FUNCTION ledger_append_only();

CREATE TABLE voice_notes (
    id                  uuid NOT NULL PRIMARY KEY,
    business_id         uuid NOT NULL REFERENCES businesses (id),
    ledger_entry_id     uuid,
    client_voice_id     uuid NOT NULL,
    object_key          text,                   -- null once audio is purged
    content_type        text,
    size_bytes          int CHECK (size_bytes BETWEEN 1 AND 10485760),
    duration_ms         int CHECK (duration_ms BETWEEN 1 AND 60000),
    state               text NOT NULL CHECK (state IN ('UPLOADED', 'TRANSCRIBING', 'TRANSCRIBED', 'FAILED', 'QUOTA_EXCEEDED')),
    consent_at          timestamptz NOT NULL,
    original_transcript text,                   -- raw ASR output, never edited
    edited_note         text CHECK (length(edited_note) <= 1000),
    model               text,
    language            text,
    confidence          numeric(4,3) CHECK (confidence BETWEEN 0 AND 1),
    version             bigint NOT NULL DEFAULT 0,
    retention_until     timestamptz NOT NULL,
    created_at          timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (business_id, ledger_entry_id) REFERENCES ledger_entries (business_id, id),
    UNIQUE (business_id, id),
    UNIQUE (business_id, client_voice_id)
);
CREATE INDEX voice_notes_entry_idx ON voice_notes (business_id, ledger_entry_id);
CREATE INDEX voice_notes_retention_idx ON voice_notes (retention_until) WHERE object_key IS NOT NULL;

CREATE TABLE detected_items (
    id              uuid NOT NULL PRIMARY KEY,
    business_id     uuid NOT NULL,
    voice_id        uuid NOT NULL,
    source_span     text NOT NULL,
    normalized_name text,
    quantity        numeric(12,3) CHECK (quantity > 0),
    unit            text,
    review_state    text NOT NULL DEFAULT 'TO_REVIEW' CHECK (review_state IN ('TO_REVIEW', 'CONFIRMED', 'REMOVED')),
    position        int NOT NULL,
    FOREIGN KEY (business_id, voice_id) REFERENCES voice_notes (business_id, id) ON DELETE CASCADE
);
CREATE INDEX detected_items_voice_idx ON detected_items (business_id, voice_id);

CREATE TABLE lexicon_entries (
    id        text NOT NULL,                     -- stable id, e.g. 'tomato'
    trade     text NOT NULL,
    canonical jsonb NOT NULL,                    -- {"fr":"Tomates","ar":"طماطم"}
    aliases   text[] NOT NULL,
    units     text[] NOT NULL DEFAULT '{}',
    version   int NOT NULL,
    PRIMARY KEY (id, trade)
);
CREATE INDEX lexicon_trade_idx ON lexicon_entries (trade, version);

CREATE TABLE sync_changes (
    seq         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    business_id uuid NOT NULL REFERENCES businesses (id),
    entity      text NOT NULL CHECK (entity IN ('CUSTOMER', 'ACCOUNT', 'LEDGER', 'VOICE', 'SETTINGS')),
    entity_id   uuid NOT NULL,
    payload     jsonb,                           -- null = tombstone
    created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX sync_changes_business_seq_idx ON sync_changes (business_id, seq);

CREATE TABLE audit_events (
    id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    business_id   uuid REFERENCES businesses (id),
    actor_user_id uuid REFERENCES users (id),
    action        text NOT NULL,
    target_id     uuid,
    details       jsonb,                         -- no secrets, no personal data
    created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX audit_events_business_idx ON audit_events (business_id, created_at);

CREATE TABLE voice_jobs (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    business_id uuid NOT NULL,
    voice_id    uuid NOT NULL,
    attempts    int NOT NULL DEFAULT 0,
    run_after   timestamptz NOT NULL DEFAULT now(),
    locked_at   timestamptz,
    last_error  text,
    done_at     timestamptz,
    FOREIGN KEY (business_id, voice_id) REFERENCES voice_notes (business_id, id) ON DELETE CASCADE
);
CREATE INDEX voice_jobs_pending_idx ON voice_jobs (run_after) WHERE done_at IS NULL;
