#!/usr/bin/env bash
set -euo pipefail
: "${GITHUB_SHA:?use a disposable Actions runner}"
export DB_PASSWORD="$(openssl rand -hex 20)"
trap 'docker compose down -v; docker rm -f lab02-registry' EXIT
docker compose config -q
docker run -d --name lab02-registry -p 127.0.0.1:5000:5000 registry:2
curl -fsS --retry 5 --retry-connrefused http://127.0.0.1:5000/v2/
build() {
  local name=$1 tag="localhost:5000/$1:$2"
  docker build --label "lab.revision=$2" -t "$tag" "$name" >&2
  docker push "$tag" >&2
  docker image inspect --format '{{index .RepoDigests 0}}' "$tag"
}
baseline=$(build api baseline)
api=$(build api "$GITHUB_SHA")
web=$(build web "$GITHUB_SHA")
test "$baseline" != "$api"
bash deploy.sh "$baseline" "$web"
bash deploy.sh "$api" "$web"
docker compose ps
url=http://127.0.0.1:8080
curl -fsS "$url/" | grep -q 'Stockroom\|STOCKROOM'
curl -fsS "$url/health" | jq -e '.status=="ok"'
curl -fsS "$url/api/items" | jq -e '.[0].name=="Monitor"'
docker compose exec -T db psql -U inventory -v ON_ERROR_STOP=1 -c "INSERT INTO items(name) VALUES ('Persistence marker')"
before=$(docker compose ps -q api)
API_IMAGE="$api" WEB_IMAGE="$web" docker compose up -d --no-deps --force-recreate --wait api
test "$before" != "$(docker compose ps -q api)"
marker() { curl -fsS --retry 6 "$url/api/items" | jq -e 'map(.name) | index("Persistence marker") != null'; }
marker
echo "PASS: new API container retained the database marker"
bash deploy.sh rollback
test "$(docker inspect --format '{{.Config.Image}}' "$(docker compose ps -q api)")" = "$baseline"
marker
echo "PASS: rollback restored previous digest and retained data"
