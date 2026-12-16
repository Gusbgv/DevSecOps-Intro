# Unit 08: Timeline

Times were logged by the script as each step happened. The evidence folder is named in UTC.

| UTC | New York | Event |
|---|---|---|
| 22:00:09 | 17:00:09 | objectives, authority and definition of recovered written to policy/recovery-objectives.md |
| 22:00:19 | 17:00:19 | v1.2 deployed and answering |
| 22:00:40 | 17:00:40 | incident acknowledged, clock started |
| 22:00:41 | 17:00:41 | evidence preserved and hashes checked (evidence/20261216T220040Z) |
| 22:00:42 | 17:00:42 | indicators of compromise reviewed |
| 22:01:54 | 17:01:54 | recovery path decided: rebuild |
| 22:01:54 | 17:01:54 | first recovery command issued |
| 22:02:07 | 17:02:07 | service restored on v1.0, clean volume, new token |
| 22:02:07 | 17:02:07 | old token refused (HTTP 401), new token accepted (HTTP 201) |
| 22:02:33 | 17:02:33 | known-good verified, recovery declared complete |

**Date (UTC):** 2026-12-16

**Measured RTO (acknowledged to verified):** 1 min 53 s

## Order check

| Check | Value |
|---|---|
| Evidence folder timestamp | 20261216T220040Z |
| Evidence preserved and hashes checked | 2026-12-16T22:00:41Z |
| First recovery command | 2026-12-16T22:01:54Z |
| Margin | 1 min 13 s |

The evidence predates the first recovery command. The hashes were checked at capture and again after copying into this folder.
