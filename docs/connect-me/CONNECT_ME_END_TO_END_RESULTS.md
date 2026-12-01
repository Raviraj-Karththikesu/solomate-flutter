# Connect Me End-to-End Results

Real host (`https://localhost:7120`, shared LocalDB catalogue `SoloMate_LiveCheck_Core_20261129`). Synthetic accounts:
the local test traveler (A) and seeded demo travelers (Aisha = B, Kasun = C, Maria for the live chat).

## Critical journeys

| Journey | Evidence | Result |
|---|---|---|
| A sends a request; B sees it pending | Script | pass |
| B accepts; both see the connection | Script | pass |
| A sends a message; B receives the real-time event over SignalR | Script (WebSockets) | pass |
| B reads the message from the server with A as the sender | Script | pass |
| Messages persist in SQL Server and survive a hub reconnect | Script; `SELECT` on `Messages` (sequence 1 to 4, text, `SentAt`) | pass |
| Duplicate `clientMessageId` stores one message | Script and SQL | pass |
| Unauthorised user cannot accept, read, send or join | Script (403, join refused, not verified) | pass |
| Anonymous cannot call the API or the hub | Script (401, connection refused) | pass |
| Blocked user cannot send; the hub unsubscribes the conversation | Script | pass |
| Self request and duplicate request rejected | Script (400) | pass |
| Notification rows for request, accept, message | SQL on `Notifications` and `OutboxEvents` | pass (database only) |
| Live chat in the Flutter app | Browser: three messages from another account appeared within about a second each; a message typed in the app was stored as sequence 4 | pass (web, long polling) |
| Two-user journey driven entirely through two app UIs | Not run: the browser pane runs one app at a time; the second user was driven by script | partial |

## Automated suites

| Suite | Result |
|---|---|
| `flutter analyze` | no issues |
| `flutter test` | 252 passed (includes 6 new realtime tests) |
| `SoloMate.ConnectMe.RuntimeTests` (fresh Release build, isolated database) | 343 passed, 0 failed |
| `SoloMate.Notifications.SqlTests` | 74 checks passed |
| Two-user script | 30 of 31 on the first full run; the one miss was a wrong ordering assumption (see the SignalR report) |

## Not covered

Decline, disconnect, report, edit/forward/delete/clear through the UI; Android (the debug APK build failed with "There is not enough space on the disk" in `mergeDebugNativeLibs`); push delivery; network-loss reconnect.
