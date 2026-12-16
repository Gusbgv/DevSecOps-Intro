# Unit 08: RTO and RPO Comparison

| Objective | Stated | Measured | Result |
|---|---|---|---|
| RTO | 15 minutes | 1 min 53 s | met |
| RPO | 1 hour | 0 missing out of 2 notes | met, but only weakly tested: the only data was the 2 starter notes, and v1.0 creates the same 2 notes on a new volume |

**Authority to declare recovery complete:** Incident commander (on-call lead)

## Where the time went

| Stage | Time |
|---|---|
| Acknowledge to evidence preserved | 0 min 01 s |
| Investigate and decide | 1 min 13 s |
| Rebuild v1.0, new volume, new token | 0 min 13 s |
| Verify and declare | 0 min 26 s |
| **Total (measured RTO)** | **1 min 53 s** |

The service was answering again 1 min 27 s after acknowledgement, before it had been proved clean.

## The gap

The stated RTO was met. The longest stage was investigation. If I had counted only the rebuild, I would have reported 0 min 13 s instead of 1 min 53 s, and the difference is the work that makes the recovery defensible: preserving evidence, finding out what the implant left, and proving it was gone.

Detection time is not in this number. The exercise begins when the incident is handed over, so the clock starts at acknowledgement. In a real incident the time between compromise and detection would be added, and it could be the largest part.

This was also a small service on one machine, with a known-good release already identified and a script ready to run. A real recovery would take longer.

## Data loss

Rebuilding on a clean volume discards everything in the old one. Note count before recovery: 2. After: 2. Missing from the live service: 0. The old database is kept in the evidence folder, so records can be reviewed and re-entered one at a time instead of trusting the whole compromised volume.
