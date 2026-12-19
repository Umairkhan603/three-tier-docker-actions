#!/usr/bin/env bash
# Run from the repo root on a prepared host with an authenticated registry.
set -euo pipefail
: "${DB_PASSWORD:?missing DB_PASSWORD}"
valid() { [[ $1 =~ ^[a-z0-9./:_-]+@sha256:[a-f0-9]{64}$ ]]; }
apply_pair() {
  export API_IMAGE="$1" WEB_IMAGE="$2"
  docker compose pull api web &&
  docker compose up -d --wait --wait-timeout 120 &&
  curl -fsS --retry 6 --retry-connrefused --max-time 8 http://127.0.0.1:8080/health | grep -q '"ok"' &&
  curl -fsS --max-time 8 http://127.0.0.1:8080/api/items | jq -e 'type=="array"' >/dev/null
}
if [[ ${1:-} == rollback ]]; then
  read -r api web < .release.previous
else
  api=${1:?api digest required}
  web=${2:?web digest required}
fi
valid "$api" && valid "$web" || exit 2
if ! apply_pair "$api" "$web"; then
  echo "Release failed"
  if [[ -f .release.current ]]; then
    read -r oldapi oldweb < .release.current
    valid "$oldapi" && valid "$oldweb" && apply_pair "$oldapi" "$oldweb" || echo 'Recovery failed' >&2
  fi
  exit 1
fi
if [[ -f .release.current ]]; then cp .release.current .release.previous; fi
printf '%s %s\n' "$api" "$web" > .release.current
echo "Healthy release: $api $web"
