# CrawlClick for Flutter

[![CI](https://github.com/crawlclick/crawlclick-flutter/actions/workflows/ci.yml/badge.svg)](https://github.com/crawlclick/crawlclick-flutter/actions/workflows/ci.yml)
[![License](https://img.shields.io/github/license/crawlclick/crawlclick-flutter)](LICENSE)

Show CrawlClick's disclosed sponsored placements in a Flutter chat app, confirm only the ones a
reader actually saw, and keep the `cc_click` id from a CrawlClick Earn click for your server's
conversion postback.

> **Status.** The [partner decision API](https://docs.crawlclick.com/partners/) and the
> [conversion postback](https://docs.crawlclick.com/advertisers/conversions/) are **Coming**: built
> and tested, not yet open. This package works against your own backend today and needs no change
> when they open. See the [status page](https://docs.crawlclick.com/start/status/).

## Your app never holds a CrawlClick key

Partner keys (`ccp_…`), the Ed25519 receipt key and conversion keys (`cck_…`) are server secrets,
and anything shipped in an app can be extracted from it. This package never calls CrawlClick. It
talks only to **your backend**, which holds the keys and calls CrawlClick with
[`@crawlclick/sdk`](https://github.com/crawlclick/crawlclick-js) or the
[`crawlclick`](https://github.com/crawlclick/crawlclick-python) Python package.

The package enforces this. A `crawlclick.com` backend URL, or any URL or header value that looks
like a `ccp_` or `cck_` key, throws `CrawlClickConfigError` when you construct the client.

```
 app (this package) ──► your backend ──► CrawlClick decision API / control API
                         holds ccp_, receipt key, cck_
```

## Install

pub.dev publishing is pending. Until then, depend on the repository:

```yaml
dependencies:
  crawlclick:
    git:
      url: https://github.com/crawlclick/crawlclick-flutter
      ref: main
```

Flutter 3.24 or later (Dart 3.5). No platform channels. Dependencies: `http`, `shared_preferences`,
`visibility_detector`.

## Show a placement in a chat answer

```dart
import 'package:crawlclick/crawlclick.dart';

final placements = Placements(
  backendBaseUrl: Uri.parse('https://app.example/api'), // your server, never crawlclick.com
  headers: () => {'authorization': 'Bearer ${session.token}'}, // your own app auth
  HTTPS is required for backend URLs. HTTP is only allowed for local
  development using `localhost`, `127.0.0.1`, `::1` or `10.0.2.2`
  (the Android emulator).
);

final fill = await placements.decide(
  const DecideRequest(query: 'best crm for a two-person startup', topics: ['crm']),
);

Column(children: [
  Text(answer),
  if (fill != null)
    SponsoredPassage(
      fill: fill,
      placements: placements,             // confirms once the reader has seen it
      onOpenLanding: (url) => launchUrl(url), // your launcher, e.g. url_launcher
    ),
]);
```

- `decide` returns `null` for no fill, any error, a non-200 and a timeout (400 ms by default). It
  never throws and never retries, because a retry would only make your answer later. A request
  outside the API's limits (query > 500 characters, > 30 topics, a topic > 60 characters) is not
  sent.
- `SponsoredPassage` shows `disclosure.passage` **exactly as written**. The word "Sponsored" is
  part of the sentence. The text is never truncated, ellipsised or merged into your answer. You
  choose typography, colour and spacing. Keep it below your answer, visibly apart. See
  [Show the disclosure](https://docs.crawlclick.com/partners/disclosure/). For plain-text output,
  use `appendPassage(answer, fill)`.
- If an LLM writes your answer, add the passage after it has finished. Never put it in the prompt.

### When does the SDK confirm?

The API requires only that you confirm what you showed. This SDK treats a placement as shown when
at least half of the passage has been on screen for one continuous second. A placement scrolled past
quickly, or built off screen in a lazy list, is never confirmed. You can change both thresholds
with `minVisibleFraction` and `minVisibleDuration`. Leave out `placements` to confirm yourself with
`placements.confirm(fill)`.

`confirm` is idempotent per decision id, is skipped once `expires_at` has passed on the device,
and retries a transport failure once. Your backend owns every other retry, following the receipt
route's backoff rules.

## Capture an Earn click in an advertiser app

When someone taps an offer in the CrawlClick Earn app, they reach your landing URL with
`cc_click=<32 hex>` added. If your app opens that URL as a universal link or app link, keep the id:

```dart
final clicks = ClickCapture(SharedPreferencesClickStore());

// In your deep-link handler:
await clicks.capture(openedUri);

// When the conversion happens (signup, purchase):
final clickId = await clicks.consume(maxAge: const Duration(days: 30)); // your attribution window
if (clickId != null) {
  await myApi.post('/crawlclick/conversion', {'click_id': clickId}); // your server reports it
}
```

Links without a valid `cc_click` are ignored, because they did not come from the Earn app. The
latest click wins. The device never reports a conversion itself: the postback needs your `cck_`
key, so your server sends it. See
[Conversion postback](https://docs.crawlclick.com/advertisers/conversions/).

## The app-backend contract

Your backend implements these routes. The reference implementation is `partner-chat/` in
[crawlclick/examples](https://github.com/crawlclick/examples).

| Route                                  | Body                                                                  | Answer                                                                                                                                                                                                |
| -------------------------------------- | --------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `POST {backend}/crawlclick/decide`     | `DecideRequest` JSON (`query`, `topics`, `url`, `safe`; all optional) | The `/v1/decide` 200 body, unchanged: `{"filled": false}` or a fill. Any non-200 is treated as no fill.                                                                                               |
| `POST {backend}/crawlclick/confirm`    | `{"decision_id": "…"}`                                                | `{"outcome": "recorded" \| "duplicate" \| "budget_exhausted" \| "expired" \| "refused" \| "gave_up"}` after the backend signs `crawlclick-receipt-v1\n<decision_id>` and posts `/v1/decide/receipts`. |
| `POST {backend}/crawlclick/conversion` | `{"click_id": "<32 hex>"}`                                            | Optional. The backend calls `/v1/conversions` with its `cck_` key.                                                                                                                                    |

## Example

[`example/`](example/) is a one-screen chat app that uses all of the above.

## Development

```bash
flutter pub get
flutter analyze
flutter test
```

Tests are hermetic. HTTP goes through `package:http/testing` `MockClient`, clocks are injected, and
the widget tests drive visibility through `visibility_detector`.

## Releasing

1. Record changes under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md).
2. To release, rename that section to `## [X.Y.Z] - YYYY-MM-DD` (the current `## 0.1.0 — 2026-12-13` heading must become `## [0.1.0] - 2026-12-13` before `v0.1.0` is tagged) and merge it.
3. Tag and push: `git tag vX.Y.Z && git push origin vX.Y.Z`.

The release workflow publishes a GitHub Release with that changelog section as its notes, and fails if the section is missing.

## Licence

Apache-2.0. See [LICENSE](LICENSE).
