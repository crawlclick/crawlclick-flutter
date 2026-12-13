import 'errors.dart';

// Why these guards exist: the most likely way a CrawlClick key ends up in an app is a developer
// pointing the SDK straight at CrawlClick "to try it" and pasting a key into a header. Both are
// refused at construction time so the mistake fails in development, not after a store release.

final RegExp _keyLike = RegExp(r'cc[pk]_[A-Za-z0-9]');

/// Whether [value] contains something shaped like a CrawlClick partner (`ccp_…`) or conversion
/// (`cck_…`) key.
bool looksLikeCrawlClickKey(String value) => _keyLike.hasMatch(value);

/// Whether [host] is CrawlClick's own (`crawlclick.com` or any subdomain).
bool isCrawlClickHost(String host) {
  final h = host.toLowerCase().replaceAll(RegExp(r'\.$'), '');
  return h == 'crawlclick.com' || h.endsWith('.crawlclick.com');
}

/// Refuses a backend URL that is CrawlClick itself, or that carries a key-like string.
///
/// The SDK's only network peer is your backend. Throws [CrawlClickConfigError].
void checkBackendUrl(Uri url) {
  if (!url.hasScheme ||
      (url.scheme != 'https' && url.scheme != 'http') ||
      url.host.isEmpty) {
    throw CrawlClickConfigError(
        'backendBaseUrl must be an absolute http(s) URL of your own backend');
  }
  if (isCrawlClickHost(url.host)) {
    throw CrawlClickConfigError(
      'backendBaseUrl points at ${url.host}. Apps must call your own backend, which holds the '
      'CrawlClick keys; never call CrawlClick from a device.',
    );
  }
  if (looksLikeCrawlClickKey(url.toString())) {
    throw CrawlClickConfigError(
        'backendBaseUrl contains something that looks like a CrawlClick key');
  }
}

/// Refuses headers whose values look like a CrawlClick key. Your own auth headers are fine.
void checkHeaders(Map<String, String> headers) {
  for (final entry in headers.entries) {
    if (looksLikeCrawlClickKey(entry.value) ||
        looksLikeCrawlClickKey(entry.key)) {
      throw CrawlClickConfigError(
        'header ${entry.key} looks like it carries a CrawlClick key. Keys stay on your server.',
      );
    }
  }
}
