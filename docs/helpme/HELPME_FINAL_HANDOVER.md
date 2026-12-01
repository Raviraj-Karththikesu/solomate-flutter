# HelpMe final handover

**Done and verified:** backend lifecycle, failure and security paths (API + DB); real GPS capture UI (unit and widget tests, web denied path); honest location labelling.

**Blocked or needs a decision:** precise location, Google navigation and live tracking (proposal included); HelpMe notification events for decline, OnTheWay, Arrived and withdraw; whether withdrawal should cancel the request; FCM credentials.

**Not verified:** Android emulator, iOS, a successful GPS fix on a device, two-device UI.

**Run the E2E:** `node scripts/helpme-e2e.mjs` (needs the local backend and demo accounts; setup is in `docs/connect-me/scripts/README.md`).
