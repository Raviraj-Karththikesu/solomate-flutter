# HelpMe security tests (real backend, all passing)

* Anonymous request: 401. Tampered token: 401.
* Invalid category, short details, missing consent: 400.
* Duplicate active request: 409. Idempotent replay: same result.
* Requester is never offered their own request.
* A helper cannot read a request before accepting (404). Outsiders get 404.
* Wrong user or the requester updating assignment status: 404. A helper cannot complete: 404.
* Cross-account feedback: 404. Second feedback: 409. Stale version: 409.
* No coordinates in any response (approximate label only).

Not tested: rate limiting under load, penetration testing, FCM token handling.
