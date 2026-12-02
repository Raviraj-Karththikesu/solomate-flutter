# Proposal: precise location and routing for HelpMe (needs lead approval)

1. Disclose requester coordinates only to the single assigned helper, only while the assignment is Assigned or OnTheWay, rounded to about 10 m until Arrived.
2. Add `GET help-assignments/{id}/route` using the existing Routes adapter. The helper's origin is supplied per call and not stored.
3. Consent: separate explicit consent text for precise sharing, revoked on cancel or complete.
4. Retention: precise coordinates purged at completion plus N days (propose 7). Never written to logs, outbox payloads or notifications.
5. Live tracking is out of scope until this is approved. If wanted: a SignalR group per assignment, one position per 15 s, stopped on any terminal status.
6. No shared-DB migration is applied without separate approval. Any migration will ship as a script for review.
