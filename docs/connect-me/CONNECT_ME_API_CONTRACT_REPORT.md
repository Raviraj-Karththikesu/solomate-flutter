# Connect Me API Contract Report

Backend: `ConnectMeController` and `ConnectMeMessagesController`, route base `api/v1/connect-me`, JWT with role
Traveler. The live Swagger document lists **27 operations** (25 original plus GET and PUT `discovery-preferences`
added in PR #30). No backend Connect Me code was changed in this work.

Legend for the last column: **Script** = exercised by the two-user script against the real host; **App** = used in the
Flutter app in a browser. `SoloMate.ConnectMe.RuntimeTests` also ran (343 passed, 52 of them SignalR checks) but its checks
were not itemised per endpoint here, so they are not credited to individual rows.

| Method and route | Flutter repository method | Verified by |
|---|---|---|
| GET `/discovery-preferences` | `discoveryPreferences` | App |
| PUT `/discovery-preferences` | `setDiscoveryPreferences` | App |
| GET `/travelers` | `travelers` | App |
| GET `/travelers/{id}` | `traveler` | App |
| POST `/requests` | `sendRequest` | Script (send, duplicate rejected 400, self rejected), App |
| GET `/requests` | `requests` | Script, App |
| POST `/requests/{id}/accept` | `accept` | Script (accept 200; a third user and the sender get 403) |
| POST `/requests/{id}/decline` | `decline` | not exercised in this pass |
| POST `/requests/{id}/cancel` | `cancelRequest` | Script (cancel returned 200 in clean-up runs) |
| GET `/connections` | `connections` | Script |
| POST `/connections/{id}/disconnect` | `disconnect` (no UI) | not exercised in this pass |
| POST `/blocks`, DELETE `/blocks/{id}`, GET `/blocks` | `block`, `unblock`, `blocks` | Script (block then a blocked send returns 403) |
| POST `/reports` | `report` | not exercised in this pass |
| GET `/chat/inbox` | `inbox` | Script, App |
| GET `/chat/connections/{id}/messages` | `messages` | Script, App; a non-member gets 403 |
| POST `/chat/messages` | `sendText` | Script, App; a non-member gets 403; a repeated `clientMessageId` stores one message |
| PUT `/chat/messages/{id}` | `edit` | not exercised in this pass |
| POST `/chat/messages/{id}/forward`, `/delete-for-me` | `forward`, `deleteForMe` | not exercised in this pass |
| POST `/chat/receipts/delivered`, `/read` | `markDelivered`, `markRead` | Script (unread 2 to 0), App |
| PATCH `/chat/connections/{id}/preferences` | `setPreferences` | not exercised in this pass |
| POST `/chat/connections/{id}/clear`, `/delete` | `clearChat`, `deleteChat` | not exercised in this pass |
| GET `/chat/connections/{id}/changes` | not used by Flutter | not exercised in this pass |

## Findings

- Messages are returned newest-first by the server; the app sorts by `sequence` for display. Sequence numbers are per
  conversation and consecutive (checked in SQL Server: 1, 2, 3, 4).
- The API returns no age, rating, distance or profile photo for travelers. The app shows none of them.
- `matchPercentage` is returned only when interests overlap; the Trip Match chip uses it.
- The hub is documented in the SignalR report.

## Test harness note

`SoloMate.ConnectMe.RuntimeTests` starts the backend from `bin/Release`. That folder was locked by two older demo hosts
(ports 5188 and 5189) and was out of date, so the suite first failed at "Swagger exposes 25 operations". It was run
against a fresh Release build in a separate folder (`SOLOMATE_TEST_BACKEND_ROOT`), where it passed 343 of 343.
The expected action and operation counts in the suite were updated from 25 to 27 for the two discovery-preferences actions.
