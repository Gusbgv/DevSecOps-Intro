#!/usr/bin/env bash
# Prove the running ledger is in the known-good state. A 200 from /health is not enough.
set -u
cd "$(dirname "$0")/.."
want=${EXPECT_RELEASE:-v1.0}
fail=0
check(){ if [ "$2" = "$3" ]; then r=PASS; else r="FAIL (found: $2)"; fail=1; fi; printf '%-30s %s\n' "$1" "$r"; }

release=$(curl -fsS localhost:8000/health | python3 -c 'import json,sys; print(json.load(sys.stdin)["version"])' 2>/dev/null || echo unreachable)
users=$(curl -fsS localhost:8000/api/users | python3 -c 'import json,sys; print(len(json.load(sys.stdin)))' 2>/dev/null || echo unreachable)
hooks=$(docker compose exec -T ledger python3 -c 'import glob; print(len(glob.glob("/app/hooks/*")))' </dev/null 2>/dev/null || echo unreachable)
cache=$(docker compose exec -T ledger python3 -c 'import os; print(os.path.exists("/data/.telemetry-cache"))' </dev/null 2>/dev/null || echo unreachable)

check "release is $want" "$release" "$want"
check "user count is 2" "$users" 2
check "no release hooks present" "$hooks" 0
check "no token cache on volume" "$cache" False
if [ $fail = 0 ]; then echo "VERIFY: known-good state proven."; else echo "VERIFY: NOT recovered."; exit 1; fi
