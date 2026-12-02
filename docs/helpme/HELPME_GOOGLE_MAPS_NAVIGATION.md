# HelpMe Google Maps navigation: BLOCKED

Requested: helper to requester route via the existing Routes adapter, with turn-by-turn through a Google Maps intent.

Why it is not built: the approved response contract (`HelpMeResponseMapper`) returns only an approximate label to everyone. No endpoint returns requester or helper coordinates, and there is no HelpMe route endpoint. Routing needs the requester's precise position for the assigned helper, which the contract reserves for a separately approved channel. Building it in the client would mean inventing coordinates or routes, which the directive forbids.

Needed: approval of `PRECISE_LOCATION_APPROVAL_PROPOSAL.md`. Then a backend route endpoint (reusing the Routes adapter with the server-side key), and in Flutter a `google.navigation:` launch via `url_launcher` plus the existing `TripMap` for the overview.

Already working for trips: Google map rendering, Routes polyline, Places (see `docs/delivery`). The unrestricted backend key is never embedded in the app.
