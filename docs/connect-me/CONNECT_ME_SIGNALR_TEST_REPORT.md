# Connect Me SignalR Test Report

## The backend contract (read from source and confirmed live)

- Hub: `/hubs/chat`, `[Authorize(Roles = Traveler)]`, enabled only when `Jwt:Enabled`, `ConnectMe:Enabled` and
  `ConnectMe:SignalR:Enabled` are on (and the host is Development).
- On connect the hub checks: authenticated Traveler, exactly one `sub`, `sid` and `exp` claim, token not expired,
  session still eligible (not revoked), account active, email verified and **no active restriction**.
- Methods: `JoinConversation(Guid)`, `LeaveConversation(Guid)`, `VerifyConversation(Guid)`. Joining re-checks the
  connection is Active, both users are eligible and **no block exists either way**.
- Event: `ConnectMeRefreshRequired`, sent to subscribed connections only, with **no payload** (no text, sender or ids).
  Messages are always read over REST. Blocks and disconnects silently unsubscribe.
- Sender identity is taken from the token on the REST send; the client cannot choose it.

There is one chat system: REST persists, the hub says "refresh". No second system was created.

## Flutter implementation

| Piece | File |
|---|---|
| SignalR adapter implementing the existing `RealtimeConnection` contract (state, connect, disconnect, dispose) plus `invoke`, `events`, `reconnected` | `lib/core/realtime/signalr_realtime_connection.dart` |
| Feature wrapper: connect, `JoinConversation`, refresh on event, rejoin after reconnect, `LeaveConversation` on stop | `lib/features/connect_me/infrastructure/connect_me_realtime.dart` |
| Chat screen uses it; fallback poll every 4 s without the hub, every 32 s with it | `chat_screen.dart` |
| Connection opened after sign-in; adapter wired only for the approved-API factory | `solo_shell.dart`, `solo_services.dart` |

Design points: the token is read from the single `SessionStore` at each negotiation and never kept; the adapter
disconnects when the session is cleared; automatic reconnect with delays 0, 2, 5, 10, 30 s; web uses long polling
(browsers cannot send an Authorization header on a WebSocket), mobile uses WebSockets; if the hub is unavailable the chat keeps polling
and nothing claims a live connection. No UI changed.

## Evidence

### Real host, two synthetic travelers plus a third (Node `@microsoft/signalr` client, WebSockets)

First full run: **30 of 31 checks passed**. The one failure was my own assumption that messages arrive oldest first; the
server returns newest first (confirmed, sequence 1 to 4 consecutive in SQL Server).

Passed: connect over WebSockets; join; `VerifyConversation` true; a third user cannot join and is not verified;
anonymous hub connection refused; sending a message produced the refresh event for the other member; the message
was read from the server with the sender identity from the token; a non-member cannot read or send (403); a repeated
`clientMessageId` stored one message; unread went from 2 to 0 after marking read; history survived a hub
reconnect; after a block the blocked user could not send (403) and the conversation was no longer verified on the hub.

A rerun of the script the same minute was not clean (the request step returned 400 because the same pair had just been blocked and unblocked), so only the first run is cited.

### Flutter web app (this build, long polling)

Signed in as the test traveler, opened a conversation; the browser made the hub requests (`GET`/`POST /hubs/chat`,
status 200). Three messages sent from another traveler's account through the API appeared in the open chat within about
a second each, while the 4 s poll is suspended when the hub is live. A message typed in the app was stored in
SQL Server (sequence 4).

### Unit tests (`connect_me_realtime_test.dart`, 6 tests, all pass)

Join on start, refresh only on the hub event, rejoin and catch up after a reconnect, a refused join is not "live",
stop leaves and ignores later events, the disabled adapter reports unavailable, the SignalR adapter refuses to connect without a session.

## Not verified

- WebSockets from the Flutter app (needs Android or iOS; web uses long polling).
- Reconnect after a real network loss, and token expiry while connected.
- Logout terminating the connection: the adapter listens for the session being cleared and disconnects, but this was
  not observed against the server.
- Android emulator run (see the final handover).
