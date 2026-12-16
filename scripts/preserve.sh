#!/usr/bin/env bash
# Capture the running ledger BEFORE any recovery step. Writes evidence/<UTC time>/.
set -euo pipefail
cd "$(dirname "$0")/.."
stamp=$(date -u +%Y%m%dT%H%M%SZ)
dir=evidence/$stamp
mkdir -p "$dir"
cid=$(docker compose ps -q ledger)
[ -n "$cid" ] || { echo "The ledger is not running, so there is nothing to preserve." >&2; exit 1; }

docker cp -q "$cid:/data/app.db" "$dir/app.db"
docker logs "$cid" > "$dir/app.log" 2>&1
curl -fsS localhost:8000/api/users > "$dir/users-live.json"
docker inspect "$cid" > "$dir/container-inspect.json"
docker image inspect "$(docker inspect -f '{{.Image}}' "$cid")" > "$dir/image-inspect.json"
docker cp -q "$cid:/data/.telemetry-cache" "$dir/telemetry-cache.txt" 2>/dev/null || echo "(not present)" > "$dir/telemetry-cache.txt"
docker cp -q "$cid:/app/hooks" "$dir/hooks"

(cd "$dir" && find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS)
echo "$stamp" > evidence/LATEST
echo "Evidence preserved in $dir"
