#!/usr/bin/env bash
# Encrypted, consistent backup of the production stack (P18): PostgreSQL dump + private audio volume.
# Usage (on the server, from the repo root):  ENV_FILE=infra/.env.prod ./scripts/backup.sh
# Output: $BACKUP_DIR/karneti-<UTC time>.tar.enc  (AES-256, PBKDF2; passphrase read from a file, never argv).
set -euo pipefail

ENV_FILE=${ENV_FILE:-infra/.env.prod}
COMPOSE="docker compose -f infra/docker-compose.prod.yml --env-file $ENV_FILE"
set -a; . "$ENV_FILE"; set +a
: "${BACKUP_DIR:?set BACKUP_DIR}" "${BACKUP_PASSPHRASE_FILE:?set BACKUP_PASSPHRASE_FILE}"
[ -r "$BACKUP_PASSPHRASE_FILE" ] || { echo "passphrase file not readable" >&2; exit 1; }

stamp=$(date -u +%Y%m%dT%H%M%SZ)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
umask 077
mkdir -p "$BACKUP_DIR"

# 1. Database: one MVCC snapshot (pg_dump is consistent by itself), custom format for pg_restore.
$COMPOSE exec -T postgres pg_dump -U "${DB_USER:-karneti}" -d karneti -Fc --no-owner > "$work/db.dump"

# 2. Audio taken right after: a note recorded in between only adds an unreferenced file (harmless);
#    a note purged in between is already marked purged in the dump (the app shows "audio expired").
$COMPOSE exec -T backend tar -C /data/voice -cf - . > "$work/voice.tar"

sha256sum "$work/db.dump" "$work/voice.tar" | sed "s#$work/##" > "$work/SHA256SUMS"
tar -C "$work" -cf - db.dump voice.tar SHA256SUMS \
  | openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -pass "file:$BACKUP_PASSPHRASE_FILE" \
  > "$BACKUP_DIR/karneti-$stamp.tar.enc"

# Keep 14 daily backups; older ones are listed, deleted only with PRUNE=1.
old=$(ls -1t "$BACKUP_DIR"/karneti-*.tar.enc | tail -n +15 || true)
if [ -n "$old" ]; then
  if [ "${PRUNE:-0}" = 1 ]; then echo "$old" | xargs rm -f --; else echo "Older than the last 14 (PRUNE=1 to delete):"; echo "$old"; fi
fi
echo "OK $BACKUP_DIR/karneti-$stamp.tar.enc"
