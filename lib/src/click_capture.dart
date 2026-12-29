import 'package:shared_preferences/shared_preferences.dart';

import 'placements.dart' show Clock;

// An Earn click reaches an advertiser's landing URL with `cc_click=<32 hex>` appended. When the
// advertiser's app opens that URL as a universal link or app link, the click id arrives here. The
// device keeps it and hands it to the advertiser's server, which sends the postback with its
// `cck_` key. The device never reports a conversion itself: the key cannot ship in an app.
// Click ids are not secrets, so ordinary app preferences are an adequate store.

final RegExp _clickId = RegExp(r'^[0-9a-fA-F]{32}$');

/// Whether [value] is a CrawlClick click id: exactly 32 hexadecimal characters.
bool isClickId(String value) => _clickId.hasMatch(value);

/// A captured click id and when it was captured.
class StoredClick {
  /// Creates a stored click.
  const StoredClick(this.clickId, this.capturedAt);

  /// The `cc_click` value.
  final String clickId;

  /// When it was captured.
  final DateTime capturedAt;
}

/// Where [ClickCapture] keeps the latest click id.
abstract interface class ClickStore {
  /// The stored click, if any.
  Future<StoredClick?> read();

  /// Replaces the stored click.
  Future<void> write(StoredClick click);

  /// Removes the stored click.
  Future<void> clear();
}

/// A [ClickStore] in memory: for tests, or apps that report within one session.
class InMemoryClickStore implements ClickStore {
  ///Creates an empty in-memory click store.
  InMemoryClickStore();

  StoredClick? _click;

  @override
  Future<StoredClick?> read() async => _click;

  @override
  Future<void> write(StoredClick click) async => _click = click;

  @override
  Future<void> clear() async => _click = null;
}

/// A [ClickStore] backed by `shared_preferences`.
class SharedPreferencesClickStore implements ClickStore {
  /// Creates the store. [prefix] namespaces its two keys.
  SharedPreferencesClickStore({this.prefix = 'crawlclick.'});

  /// Key prefix.
  final String prefix;

  String get _idKey => '${prefix}cc_click';
  String get _atKey => '${prefix}cc_click_at';

  @override
  Future<StoredClick?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_idKey);
    final at = prefs.getInt(_atKey);
    if (id == null || at == null || !isClickId(id)) return null;
    return StoredClick(
        id, DateTime.fromMillisecondsSinceEpoch(at, isUtc: true));
  }

  @override
  Future<void> write(StoredClick click) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_idKey, click.clickId);
    await prefs.setInt(_atKey, click.capturedAt.toUtc().millisecondsSinceEpoch);
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_idKey);
    await prefs.remove(_atKey);
  }
}

/// Captures `cc_click` from an opened link and keeps it until your server reports the conversion.
///
/// The latest click wins, as with a first-party cookie. Set [ClickCapture.pending]'s `maxAge` to
/// your own attribution window.
class ClickCapture {
  /// Creates a capture over [store].
  ClickCapture(this.store, {Clock? now}) : _now = now ?? DateTime.now;

  /// Where the click id is kept.
  final ClickStore store;
  final Clock _now;

  /// Reads `cc_click` from [link] and stores it if it is a valid click id.
  ///
  /// Returns the click id, or null when the link carries none or an invalid one. Links without
  /// `cc_click` did not come from the Earn app and must not be reported.
  Future<String?> capture(Uri link) async {
    final raw = link.queryParameters['cc_click'];
    if (raw == null) return null;
    final value = raw.trim();
    if (!isClickId(value)) return null;
    await store.write(StoredClick(value, _now().toUtc()));
    return value;
  }

  /// The stored click id if it is younger than [maxAge]; an older one is cleared and null returned.
  Future<String?> pending({required Duration maxAge}) async {
    final click = await store.read();
    if (click == null) return null;
    if (_now().toUtc().difference(click.capturedAt) > maxAge) {
      await store.clear();
      return null;
    }
    return click.clickId;
  }

  /// Returns the stored click id within [maxAge] and clears it. Call when the conversion happens,
  /// then send the id to your server, which posts `/v1/conversions`.
  Future<String?> consume({required Duration maxAge}) async {
    final id = await pending(maxAge: maxAge);
    if (id != null) await store.clear();
    return id;
  }
}
