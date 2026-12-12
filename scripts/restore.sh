#!/usr/bin/env bash
# Restores an encrypted backup into a SEPARATE database (default karneti_restore) and checks it (P18).
# It never touches the live database or the live audio volume. Switching production to the restored
# copy is a manual, documented step (docs/OPERATIONS.md).
# Usage: ENV_FILE=infra/.env.prod ./scripts/restore.sh /var/backups/karneti/karneti-<stamp>.tar.enc [target_db]
set -euo pipefail

file=${1:?backup file}
target=${2:-karneti_restore}
[ "$target" != karneti ] || { echo "refusing to restore over the live database" >&2; exit 1; }
ENV_FILE=${ENV_FILE:-infra/.env.prod}
COMPOSE="docker compose -f infra/docker-compose.prod.yml --env-file $ENV_FILE"
set -a; . "$ENV_FILE"; set +a
user=${DB_USER:-karneti}

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
umask 077
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass "file:${BACKUP_PASSPHRASE_FILE:?}" -in "$file" \
  | tar -C "$work" -xf -
(cd "$work" && sha256sum -c SHA256SUMS)

$COMPOSE exec -T postgres dropdb -U "$user" --if-exists "$target"
$COMPOSE exec -T postgres createdb -U "$user" "$target"
$COMPOSE exec -T postgres pg_restore -U "$user" -d "$target" --no-owner --exit-on-error < "$work/db.dump"

# Every invariant query must return 0 rows.
problems=$($COMPOSE exec -T postgres psql -U "$user" -d "$target" -At -v ON_ERROR_STOP=1 \
  < backend/src/main/resources/db/verify/ledger_invariants.sql | wc -l)
migrations=$($COMPOSE exec -T postgres psql -U "$user" -d "$target" -At \
  -c "select max(version::int) from flyway_schema_history where success")
mkdir -p "$work/voice" && tar -C "$work/voice" -xf "$work/voice.tar"
echo "Restored into $target: schema V$migrations, $(find "$work/voice" -type f | wc -l) audio files, invariant problems: $problems"
[ "$problems" -eq 0 ] || { echo "INVARIANTS FAILED" >&2; exit 2; }
echo "Audio extracted for inspection only; copy it to a volume when switching (see docs/OPERATIONS.md)."
