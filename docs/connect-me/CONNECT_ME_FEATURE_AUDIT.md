# Connect Me Feature Audit

Date: 2026-12-01. Branch: `feat/raviraj-connectme-signalr` (stacked on `feat/raviraj-google-maps-integration`).

## Source baseline (read first)

- There is **no `feat/prasanna-connect-me` branch** on the Flutter remote and no `assets/images/connect_me` folder.
  The only Flutter Connect Me code is the implementation merged in PR #5 and restyled in PR #7, both by this
  delivery. No Prasanna Flutter work was found to preserve, and no approved Connect Me screenshots exist in the repository.
- Prasanna's **backend** branches exist and were merged earlier (`feat/prasanna-connectme`, `-integration`,
  `-notification-producer`); this work did not change backend Connect Me code.
- Status words: **Verified** means seen working against the real backend; **Source only** means implemented but not
  exercised; **Not supported** means no backend contract exists.

## Features

| Feature | Status | Flutter file | Backend endpoint | Notes |
|---|---|---|---|---|
| Entry from bottom navigation | Verified | `solo_shell.dart` | n/a | |
| Explore Travelers list | Verified | `connect_me_tab.dart` | `GET /api/v1/connect-me/travelers` | First page only; the API returns a cursor but the list does not load more |
| Search and filter chips (All, Trip Match, Verified) | Verified (browser) | `connect_me_tab.dart` | same, `search`, `verifiedOnly` | Trip Match filters on the server's `matchPercentage` |
| Traveler card: name, country flag, interests, match % | Verified | `connect_me_tab.dart` | same | Age, rating, distance, photo are **not returned by the API**, so none are shown |
| Traveler details | Verified | `traveler_profile_screen.dart` | `GET /travelers/{id}` | |
| Send request, confirmation, sent dialog | Verified | `connect_widgets.dart` | `POST /requests` | |
| Receiver sees request, accept, decline | Accept verified end to end; decline source only | `connect_me_tab.dart` | `GET /requests`, `POST .../accept`, `.../decline` | |
| Cancel sent request | Verified (API) | `connect_me_tab.dart` | `POST .../cancel` | |
| Duplicate, self, wrong-user accept prevented | Verified (API) | n/a | n/a | See the end-to-end results |
| Connections list | Verified | via Chats | `GET /connections` | |
| Disconnect | **Source only, no UI** | repository has `disconnect` | `POST /connections/{id}/disconnect` | No approved control exists; not added |
| Block / unblock | Verified (API); UI source | `traveler_profile_screen.dart`, `connect_me_tab.dart` | `POST/DELETE/GET /blocks` | |
| Report | Source only | `traveler_profile_screen.dart` | `POST /reports` | |
| **Saved travelers (Save / Unsave)** | **Not supported** | none | none | The backend has no saved-traveler contract (searched controllers, entities, inventory). Nothing was invented |
| Chat list, unread, search, archive | Verified | `chat_inbox_view.dart` | `GET /chat/inbox` | |
| Send and receive messages | Verified end to end | `chat_screen.dart` | `POST /chat/messages`, `GET /chat/connections/{id}/messages` | Persisted in SQL Server |
| **Real-time (SignalR)** | **Verified in the browser** | `connect_me_realtime.dart`, `core/realtime/signalr_realtime_connection.dart` | `/hubs/chat` | See the SignalR report |
| Edit, forward, delete-for-me, clear, delete chat | Source only | `chat_screen.dart` | matching `/chat/...` endpoints | Not exercised in this pass |
| Read and delivered receipts | Read verified (API and UI "Read") | `chat_screen.dart` | `POST /chat/receipts/read`, `/delivered` | |
| Notifications for request, accept, message | Verified in the database | n/a | Notifications module | Rows `connection.requested`, `connection.accepted`, `chat.message.created` created. **Push (FCM) not delivered**: no credentials |
| Offline state | Not verified | | | |
| Image loading | n/a | | | Travelers have no photos in the API; coloured initials are used |
