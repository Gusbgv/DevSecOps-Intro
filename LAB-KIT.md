# About these lab files

This is a **reconstruction** of the Unit 08 midterm target. It is not the instructor's original.

The lab page links to `inno-devops-labs/DevSecOps-Intro`, which does not contain the ledger app, `preserve.sh` or `verify.sh`. These files were rebuilt, with help from Claude (AI), from the behavior described on the lab page and in the Unit 08 lecture slides.

| Described in the course material | Rebuilt here |
|---|---|
| Three releases: v1.0 clean, v1.1 and v1.2 share an implant | `releases/` |
| Unseeded admins `svc-telemetry` and `svc-metrics` | `releases/v1.1/hooks`, `releases/v1.2/hooks` |
| API token written to `/data/.telemetry-cache` | same hook |
| Hook under `/app/hooks` runs on every start | `app.py` runs any hook it finds |
| O(n^2) `/api/report`, writes capped at 30 a minute | `app.py` |
| Hashed evidence set | `scripts/preserve.sh` |
| Four recovery checks | `scripts/verify.sh` |

Details the material does not give, such as the seed data, the hook's file name and the exact output wording, are guesses.

The implant is inert. It only edits this lab's own data volume, and nothing is sent anywhere. The service listens on 127.0.0.1 only.
