# Two-user E2E results

API level (`scripts/helpme-e2e.mjs`): **39/39**. Requester Liam, helpers Nimali and Kasun (Helping Mode on, available at Kandy Lake). Flow: request, offers, concurrent accept (one 200, one 409), ON_THE_WAY, ARRIVED, requester completes, feedback, 6 history entries.

Failure paths (`scripts/helpme-failures.mjs`): **20/21**. The single miss is a wrong expectation in the script. Helper withdrawal (204) leaves the request Cancelled (7), recorded as an open question.

NOT done: two-device UI run, Android emulator run (RAM and disk limits; the debug APK predates the GPS code), helper map and route step (blocked).
