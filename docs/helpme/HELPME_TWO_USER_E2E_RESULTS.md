# Two-user E2E results

API level (`scripts/helpme-e2e.mjs`): **39/39**. Requester Liam, helpers Nimali and Kasun (Helping Mode on, available at Kandy Lake). Flow: request, offers, concurrent accept (one 200, one 409), ON_THE_WAY, ARRIVED, requester completes, feedback, 6 history entries.

Failure paths (`scripts/helpme-failures.mjs`): **20/21**. The single miss is a wrong expectation in the script. Helper withdrawal (204) leaves the request Cancelled (7), recorded as an open question.

NOT done: two-device UI run, Android emulator run (RAM and disk limits; the debug APK predates the GPS code), helper map and route step (blocked).

## Update: withdrawal returns the request to Searching (backend PR #33, not merge-ready)
`scripts/helpme-withdraw.mjs` against the backend branch with the matching worker on: 13/15. Verified: withdrawal 204, request back to Searching, assignment closed, the withdrawing helper is not re-offered, a helper who became available afterwards is offered the request.
**Failed:** that helper's accept returns 409. `HelpAssignments` has a unique index on `HelpRequestId` and the accept path rejects any request that already has an assignment row. Fixing it needs a shared-DB migration (filtered unique index on active statuses), which is not applied without approval. Helpers whose offers were withdrawn at the first accept are also never re-offered (approved `HelpOfferHistoryPolicy`).
