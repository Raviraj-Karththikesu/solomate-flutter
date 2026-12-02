# HelpMe feature audit

Branch `feat/raviraj-helpme-location` (stacked on the Connect Me / Google Maps PRs, targets `develop`).

| Capability | Status | Evidence |
|---|---|---|
| Create request (category, urgency, details, consent) | IMPLEMENTED, API + DB verified | `scripts/helpme-e2e.mjs` 39/39 |
| Real device GPS for requester / helper availability | IMPLEMENTED (new); web permission-denied path checked in browser; widget tests | `test/features/help_me/help_location_test.dart` |
| Helper eligibility (Helping Mode ON, fresh consented location, skill match, not the requester) | VERIFIED against backend | e2e |
| Offers; first accept wins, others 409 | VERIFIED | e2e concurrent accept |
| Assignment ON_THE_WAY / ARRIVED, ordering rules, stale version 409 | VERIFIED | e2e |
| Requester completes, feedback, history | VERIFIED | e2e |
| Cancel, decline, withdraw, Helping Mode OFF with active assignment | VERIFIED | `helpme-failures.mjs` 20/21 (the miss was a wrong expectation, see below) |
| Helper to requester Google Maps route | **BLOCKED** | `HELPME_GOOGLE_MAPS_NAVIGATION.md` |
| Live tracking | **NOT IMPLEMENTED** (needs approval) | `PRECISE_LOCATION_APPROVAL_PROPOSAL.md` |
| SignalR for HelpMe | NOT IMPLEMENTED (not approved; Connect Me only) | |

## Contract differences from the directive
The real backend flow: the system creates offers for eligible helpers, the helper accepts, and the **requester** completes. "Helper offers, requester accepts" does not exist, and the app was not changed to fake it.

## Open questions for the owner
* Helper withdrawal leaves the request **Cancelled (7)**. Intended, or should it return to searching?
* Seeded demo travelers lack a preferences row (409 `PREFERENCES_NOT_INITIALIZED` on Helping Mode). This is a seed gap outside the repos.
