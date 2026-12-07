# Connect Me Flutter Integration

Chain verified for the paths marked in the other reports:

Screen -> repository (`ConnectMeApiRepository`) -> shared protected `ApiClient` (JWT from the one `SessionStore`) ->
ASP.NET Core controller -> service -> repository -> SQL Server -> back into the screen.

| Area | Result |
|---|---|
| API base URL | `SOLOMATE_API_ORIGIN` build define; strict HTTPS origin validation already in `ApiConfig` |
| Bearer token, 401 handling | Existing `AuthenticatedApiTransport`: a 401 clears the session and returns to sign-in |
| DTO parsing and null handling | `Json` reader; optional fields (country, match, bio) handled as null; no value is invented |
| Loading, empty, error states | `LoadableView` for Discover, Requests, Chats ("No travelers found", "No requests", etc.) |
| Pagination | The API offers a cursor; the app loads the first page only (gap) |
| Search and filters | Server-side: `search`, `verifiedOnly`; Trip Match filters the page on `matchPercentage` |
| Request mutations | Send, accept, decline, cancel use `expectedVersion`; conflicts show "already answered or changed" |
| Chat history and send | REST, sorted by `sequence`; `clientMessageId` makes a retry safe |
| Real-time | New in this work: SignalR adapter and `ConnectMeRealtime` (see the SignalR report) |
| Logout | Clearing the session also disconnects the hub adapter (code path; not observed live) |

## Architecture notes

- The existing `core/realtime` contract (`RealtimeConnection`, `RealtimeConfig`, `DisabledRealtimeConnection`) was reserved
  for exactly this; it is implemented, not replaced. `SoloServices.forTesting` and `.disabled` still use the disabled
  adapter, so existing tests are unchanged. Only the approved-API factory builds the SignalR adapter.
- One new dependency: `signalr_netcore`.
- No change to ViewModels, navigation, themes or any visual widget.

## Known gaps

- Saved travelers: no backend contract, no UI.
- Disconnect: repository method exists, no approved control in the UI.
- Pagination of travelers; offline banner; the chat inbox still polls (the hub sends events per conversation, not per inbox).
