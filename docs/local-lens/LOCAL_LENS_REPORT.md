# Local Lens (traveler app)

Experiences offered by approved local businesses (food, guides, new places, festivals, culture, outdoors), browsable by travelers.

## What was built
* **Backend** (solomate-backend PR #34): read-only `GET api/v1/local-lens/categories`, `/listings` (category, search, paging) and `/listings/{id}`. Traveler role only. Returns only listings with status `Published`, from `Approved` providers, in active categories. Only the business name is exposed about the provider. No schema change.
* **Flutter**: Explore now has a "Destinations | Local Lens" switch. Local Lens shows search, category chips (taken from the server, not hard-coded), listing cards (title, category, business, place, price range) and a detail screen. Loading, empty and retry-on-error states. The detail screen states that booking and contact are not available yet.
* Categories come from the admin-managed catalogue (see `solomate-angular/docs/portals`).

## Verified
| What | How | Result |
|---|---|---|
| Endpoint security | script, real backend | anonymous 401, provider account 403 |
| Filtering, search, paging, detail | script | category filter, search "Kandy" returns 2, detail 200, unknown id 404, pageSize 500 400 |
| Flutter unit and widget tests | `flutter test` | 269 passed (9 new: price label, repository parsing and bad data, chips and filtering, empty, retry, detail) |
| Static analysis | `flutter analyze` | clean |
| Real UI against real data | Flutter web release build at phone width, signed in as a demo traveler | Local Lens lists the 6 published listings with prices; the Adventure filter shows 1; detail screen opens |

## Not done / limits
* **No publishing path in the app.** Listing review submission and profile submission are policy-gated in the backend, so nothing becomes Published through the app. Demo data was published by a documented local SQL step (`scripts/seed-local-lens-listings.mjs`, local database only). Real content needs the lead to approve the provider submission and listing review policies.
* No photos, booking, contact or map for listings (media uploads are policy-gated; no contact contract exists).
* No automated backend tests for the new endpoints (verified live only).
* Not checked: Android/iOS, dark mode, large lists beyond one page (paging is in the API; the screen loads the first page of 20).
