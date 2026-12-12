# ERD — Karneti (Flyway V1–V3)

```mermaid
erDiagram
  users ||--o{ businesses : owns
  users ||--o{ memberships : has
  businesses ||--o{ memberships : has
  users ||--o{ refresh_sessions : has
  users ||--o{ reset_challenges : has
  businesses ||--o{ customers : "business_id"
  customers ||--|| customer_accounts : "(business_id, id)"
  customers ||--o{ ledger_entries : "(business_id, id)"
  ledger_entries ||--o| ledger_entries : "REVERSAL original_entry_id"
  businesses ||--o{ voice_notes : has
  ledger_entries ||--o{ voice_notes : "(business_id, ledger_entry_id)"
  voice_notes ||--o{ detected_items : "(business_id, voice_id)"
  voice_notes ||--o{ voice_jobs : "(business_id, voice_id)"
  businesses ||--o{ sync_changes : feed
  businesses ||--o{ audit_events : logs
  lexicon_entries
```

Invariants enforced in SQL: amounts `NUMERIC(18,3)`, `amount > 0`, `balance >= 0`, `delta` generated (CREDIT +, PAYMENT/REVERSAL −), unique `(business_id, client_operation_id)`, one REVERSAL per entry, REVERSAL requires `original_entry_id` + `reason`, ledger append-only (trigger blocks UPDATE/DELETE/TRUNCATE), composite tenant FKs, `limit_enabled` false / `limit_amount` 100.000 by default, currency fixed to TND.
