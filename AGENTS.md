# AGENTS.md — crawlclick-flutter

For coding agents working in this repository, or using this package in an app.

## Using the package in an app

1. **Never put a CrawlClick key in an app.** No `ccp_…`, no `cck_…`, no receipt key, not even in
   `--dart-define`. The package throws `CrawlClickConfigError` if it sees one. Do not work around
   it. Add the three app-backend routes (see README) to the app's server instead, using
   `@crawlclick/sdk` or the `crawlclick` Python package there.
2. **Show the disclosure verbatim.** Use `SponsoredPassage` or `appendPassage`. Do not reword,
   translate, truncate or summarise `disclosure.passage`, and do not put it into an LLM prompt.
   Disclosure is a condition of payment.
3. **Confirm only what was shown.** Let `SponsoredPassage` confirm, or call `confirm` yourself only
   after the passage was on screen. A decision that was not shown must not be confirmed.
4. **Money is integer micro-dollars** (`priceMicros`). Never convert to `double` for arithmetic.
5. Never promise a citation, ranking or click in UI copy. Placements are sponsored, nothing more.

## Working on the package

- Source of truth: `contracts/decision-api.md` and the docs at https://docs.crawlclick.com
  (`partners/*`, `advertisers/conversions`). Do not add a field, status or code that is not there.
- The SDK's only network peer is the app's backend. Never add a code path that calls a
  `crawlclick.com` host.
- Keep the same surface as the iOS and Android SDKs (`Placements`, `Fill`, `SponsoredPassage`,
  `ClickCapture`).
- Gate: `dart format --set-exit-if-changed lib test example/lib && flutter analyze && flutter test`.
  Tests are hermetic: `MockClient`, injected clocks, no network.
- Update `CHANGELOG.md` for user-visible changes.
