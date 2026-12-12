#!/usr/bin/env bash
# Read-only smoke test of a running stack (P18). Creates no data.  Usage: ./scripts/smoke.sh https://karneti.example.tn
set -euo pipefail
base=${1:?base URL}
fail=0
check() { # name, expected status, curl args...
  local name=$1 want=$2; shift 2
  local got; got=$(curl -s -o /dev/null -w '%{http_code}' "$@")
  if [ "$got" = "$want" ]; then echo "ok   $name ($got)"; else echo "FAIL $name: $got, expected $want"; fail=1; fi
}
check "readiness"           200 "$base/actuator/health/readiness"
check "web app"             200 "$base/"
check "deep link served"    200 "$base/customers"
check "API needs a token"   401 "$base/api/v1/customers"
check "unknown API denied"  401 "$base/api/v1/nope"
# Only health is proxied: anything else under /actuator falls back to the web app, never to Spring.
if curl -s "$base/actuator/env" | grep -q '"propertySources"'; then echo "FAIL actuator exposed"; fail=1; else echo "ok   actuator hidden"; fi
if [[ $base == https://* ]]; then
  curl -sI "$base/" | grep -qi '^strict-transport-security' && echo "ok   HSTS" || { echo "FAIL HSTS"; fail=1; }
fi
exit $fail
