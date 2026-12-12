#!/usr/bin/env bash
# Builds the Flutter Web app for one environment. The API URL is compiled in; no secret goes into assets.
# Usage: ./scripts/build-web.sh https://karneti.example.tn
set -euo pipefail
api=${1:?HTTPS API base URL}
[[ $api == https://* ]] || { echo "API URL must be https://" >&2; exit 1; }
cd "$(dirname "$0")/../app"
flutter build web --release --dart-define=API_BASE_URL="$api"
# Guard: nothing that looks like a key in the bundle.
if grep -rIlE "DEEPGRAM|sk_live_|BEGIN PRIVATE KEY|KARNETI_JWT_SECRET" build/web; then
  echo "secret-like string found in build/web" >&2; exit 1
fi
echo "build/web ready for $api"
