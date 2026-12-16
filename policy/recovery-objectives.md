# Unit 08: Recovery Objectives

Written at 2026-12-16T22:00:09Z, before the incident clock started.

- **Stated RTO:** 15 minutes
- **Stated RPO:** 1 hour
- **Authority to declare recovery complete:** Incident commander (on-call lead)
- **Definition of recovered:** the service answers, `verify.sh` passes all four invariants for v1.0, and the old API token is refused.
