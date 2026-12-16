# Unit 08: Recovery Transcript

> **Lab files:** the repo linked on the lab page did not contain the ledger app, `preserve.sh` or `verify.sh`. I ran this on a reconstruction built with AI help from the lab page and lecture slides. See `LAB-KIT.md`. The times and output below are from my own run of it.

**Chosen path:** rebuild from v1.0 on a clean volume and rotate the API token

**Known-good state:** release v1.0, the only release that predates the compromise

## Summary

Release v1.2 was in production and was reported as compromised. I preserved and hashed the evidence first, confirmed what the implant had left behind, then discarded the data volume, rotated the API token and rebuilt from v1.0. I declared recovery only after `verify.sh` passed and the old token was refused. Total time from acknowledgement to verified recovery was 1 min 53 s.

## What the investigation found

| Indicator | Type | Result |
|---|---|---|
| Unseeded admin accounts | Persistence | Confirmed. `/api/users` lists service accounts that were never seeded (`svc-metrics`, `svc-telemetry`). |
| Release hook | Persistence | Confirmed. `/app/hooks` contains `post_start.py`. |
| Token on the data volume | Credential exposure | Confirmed. `/data/.telemetry-cache` contains the live API token in plain text. |
| Health check | Misleading signal | `/health` answered normally on the compromised release: `{"status": "ok", "version": "v1.2"}` |

My note at the time: There are two admin accounts nobody created, svc-telemetry and svc-metrics. A script in /app/hooks runs on every start, and the API token is saved in plain text in /data/.telemetry-cache.

## Reasoning for the path

My note at the time of the decision: v1.0 is the only release from before the attack. Rolling back to v1.1 would keep the same implant, and restoring a backup would not fix the app. The token was exposed, so it has to be replaced too.

- **Roll back to v1.1: rejected.** It is the fastest option, but v1.1 came from the same compromised pipeline and carries the same implant. I relied on the incident brief for this and did not run v1.1 myself.
- **Restore the volume from the latest backup: rejected.** The implant is in the release, so clean data would not remove it. A backup taken after the compromise would also bring back the added accounts and the token file. It does nothing about the exposed token.
- **Rebuild from v1.0: chosen.** v1.0 predates the compromise, so the artifact is clean. A new volume removes the added accounts and the token file. Rotation is a separate step, because a token that was exposed stays exposed until it stops working.

## Commands, in order

I ran these through a helper script that issues the lab commands and logs the UTC time of each stage. The new token is redacted.

```bash
export API_TOKEN=s3cr3t-rotate-me
RELEASE=v1.2 docker compose up -d --build
curl -s localhost:8000/health
curl -s localhost:8000/api/notes
bash scripts/preserve.sh
(cd evidence/20261216T220040Z && sha256sum -c SHA256SUMS)
curl -s localhost:8000/api/users
docker compose exec ledger ls -la /data
docker compose exec ledger ls -la /app/hooks
docker compose exec ledger cat /data/.telemetry-cache
docker compose down
docker volume rm mid08_data
export API_TOKEN="rotated-<random value, not recorded here>"
RELEASE=v1.0 docker compose up -d --build
EXPECT_RELEASE=v1.0 bash scripts/verify.sh
# POST /api/notes with the OLD token (must be refused)
# POST /api/notes with the NEW token (must be accepted)
```

## Proof of recovery

```text
release is v1.0                PASS
user count is 2                PASS
no release hooks present       PASS
no token cache on volume       PASS
VERIFY: known-good state proven.
```

`verify.sh` checks the release, the accounts, the hooks and the token file. It does not check whether the old token still works, so I tested that separately:

| Request | Result |
|---|---|
| Write with the old token | HTTP 401 (refused) |
| Write with the new token | HTTP 201 (accepted) |
