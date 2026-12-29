# Changelog

## [Unreleased]

- Improved package metadata and added Pana and publish dry-run checks to CI (#2).
- `Placements.confirm` no longer marks a decision as confirmed before the backend responds, so a
  confirmation that fails both attempts with a transport error can be retried instead of returning
  `alreadyConfirmed` (#10). Concurrent calls for the same decision id still send only once.
- Added a data handling guide covering SDK storage, network requests, click
  attribution and app store privacy declarations (#4).
- `SponsoredPassage`: ensure tappable passages meet 48×48 minimum tap-target guidelines and add
  semantics, contrast, tap-target, and 2× text-scale tests.
- `checkBackendUrl` requires HTTPS for the backend (HTTP only for localhost,
  127.0.0.1, ::1 and 10.0.2.2), matching the Android SDK (#11).
- `Fill.fromJson` refuses a fill with an unknown disclosure format or a blank
  label, matching the Android SDK (#12).

## 0.1.0 — 2026-12-13

First release.

- `Placements`: ask your backend for a placement (`POST /crawlclick/decide`) and confirm the one
  the reader saw (`POST /crawlclick/confirm`). Never throws in the answer path, never retries a
  decide, confirms each decision once, and skips anything past `expires_at`.
- `Fill`, `Disclosure`, `DecideRequest`: the decision API's shapes, with its documented limits.
- `SponsoredPassage`: shows `disclosure.passage` verbatim and confirms after it has been at least
  half visible for one second.
- `ClickCapture`: keeps the `cc_click` id from an Earn click for your server's conversion postback,
  with in-memory and `shared_preferences` stores.
- Guards that refuse a CrawlClick host as the backend and any key-like (`ccp_…`, `cck_…`) value.
