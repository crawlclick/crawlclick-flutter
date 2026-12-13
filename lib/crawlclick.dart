/// CrawlClick for Flutter apps.
///
/// The app never holds a CrawlClick credential. Partner keys (`ccp_…`), the Ed25519 receipt key
/// and conversion keys (`cck_…`) are server secrets: anything shipped in an app binary can be
/// extracted from it. This package therefore talks only to *your own backend*, which holds those
/// keys and calls CrawlClick with `@crawlclick/sdk` or the `crawlclick` Python package.
///
/// - [Placements] asks your backend for a placement and confirms the ones the reader saw.
/// - [SponsoredPassage] renders the disclosure verbatim and confirms only after it was seen.
/// - [ClickCapture] keeps the `cc_click` id from an Earn click until your server reports it.
library;

export 'src/click_capture.dart';
export 'src/errors.dart';
export 'src/fill.dart';
export 'src/guards.dart';
export 'src/placements.dart';
export 'src/sponsored_passage.dart';
