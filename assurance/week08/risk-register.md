# Unit 08: Revised Risk Register

Ratings are likelihood / impact. "Before" is the view going into the exercise. "After" is the reassessment once it was finished.

| ID | Risk | Before | After | What the exercise revealed | Next action |
|---|---|---|---|---|---|
| R1 | **Adversarial recovery:** a fast rollback brings the attacker back | Low / Medium | High / High | v1.1 shares the implant, so the normal rollback target was not safe. Only v1.0 could be used. | Record the known-good release in the runbook. Ban rollback by "previous version" during a security incident. |
| R2 | **Credential exposure:** an exposed API token still works after recovery | Not tracked | High / High | Confirmed. `/data/.telemetry-cache` contains the live API token in plain text. `verify.sh` does not test for this, so it could pass with the old token still valid. My own test returned HTTP 401 for the old token. | Add an old-token test to `verify.sh`. Rotate the token in every recovery. |
| R3 | A green health check is accepted as recovery | Medium / Medium | High / High | `/health` answered normally on the compromised release: `{"status": "ok", "version": "v1.2"}`, while the implant was active. | Require `verify.sh` before anyone can declare recovery. |
| R4 | The build pipeline is still compromised | Not tracked | High / High | Rebuilding v1.0 cleaned the service, not the pipeline that produced v1.1 and v1.2. The next release could carry the implant again. This risk is still open. | Freeze releases until the pipeline is investigated. Sign and verify build artifacts. |
| R5 | Clean-volume recovery loses valid data, or a tainted backup is trusted | Low / Medium | Medium / Medium | The rebuild replaced the volume (note count before: 2, after: 2, missing: 0). Restoring the old volume would have brought the implant's changes back. | Keep dated backups with a hash. Review records before bringing them back. |
| R6 | The stated RTO hides most of the work | Not tracked | Medium / Medium | The rebuild took 0 min 13 s, the full recovery took 1 min 53 s. | Measure from acknowledgement to verified, and rehearse it. |
| R7 | The user list is readable without logging in | Not tracked | Medium / Medium | I read `/api/users`, including admin names, with no token. It helped the investigation, but it would help an attacker too. | Require a token on `/api/users`. |
| R8 | One cheap request causes expensive work (`/api/report`) | Not tracked | Medium / High | One unauthenticated GET makes the server compare every note with every other note. With 200 notes a call took 0.049596 s. After the fix it took 0.004976 s with 200 notes. Fix: Capped the report to the 50 newest notes, so one request can never cause more than 2,500 comparisons. | Keep the fix, and add a limit on reads as well as writes. |
