import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'fill.dart';
import 'guards.dart';

/// Returns the current time. Injected so tests can control expiry.
typedef Clock = DateTime Function();

/// Asks your backend for placements and confirms the ones that were shown.
///
/// Your backend implements the app-backend contract (see the README):
/// `POST {backendBaseUrl}/crawlclick/decide` and `POST {backendBaseUrl}/crawlclick/confirm`.
/// It holds the partner key and receipt key; this class never sees either.
class Placements {
  /// Creates a client for [backendBaseUrl], your own server.
  ///
  /// [client] is the HTTP client (inject one for tests or your own stack). [headers] supplies
  /// your app's own auth headers on every call. Throws `CrawlClickConfigError` if the URL is a
  /// CrawlClick host or any value looks like a CrawlClick key.
  Placements({
    required Uri backendBaseUrl,
    http.Client? client,
    Map<String, String> Function()? headers,
    this.decideTimeout = const Duration(milliseconds: 400),
    this.confirmTimeout = const Duration(seconds: 10),
    Clock? now,
  })  : _base = _trimSlash(backendBaseUrl),
        _client = client ?? http.Client(),
        _headers = headers,
        _now = now ?? DateTime.now {
    checkBackendUrl(_base);
    final h = headers?.call();
    if (h != null) checkHeaders(h);
  }

  final Uri _base;
  final http.Client _client;
  final Map<String, String> Function()? _headers;
  final Clock _now;
  final Set<String> _confirmed = <String>{};
  final Set<String> _inFlight = <String>{};

  /// Your latency budget for a placement. A slower answer is treated as no fill.
  final Duration decideTimeout;

  /// How long to wait for the backend's confirm answer.
  final Duration confirmTimeout;

  static Uri _trimSlash(Uri u) =>
      u.replace(path: u.path.replaceAll(RegExp(r'/+$'), ''));

  Uri _route(String name) =>
      _base.replace(path: '${_base.path}/crawlclick/$name');

  Map<String, String> _requestHeaders() {
    final own = _headers?.call() ?? const <String, String>{};
    checkHeaders(own);
    return {...own, 'content-type': 'application/json'};
  }

  /// Asks for a placement. Returns null on no fill, on any error and on timeout.
  ///
  /// Never throws and never retries: a retry would only make the answer later.
  Future<Fill?> decide(DecideRequest request) async {
    if (!request.isWithinLimits) return null;
    try {
      final response = await _client
          .post(_route('decide'),
              headers: _requestHeaders(), body: jsonEncode(request.toJson()))
          .timeout(decideTimeout);
      if (response.statusCode != 200) return null;
      return Fill.fromJson(jsonDecode(response.body));
    } catch (_) {
      return null;
    }
  }

  /// Whether this client has already sent a confirm for [decisionId].
  bool hasConfirmed(String decisionId) => _confirmed.contains(decisionId);

  /// Confirms a placement the reader saw. Call it only after the passage was shown.
  ///
  /// Idempotent per decision id once the backend responds: a later call returns
  /// [ConfirmOutcome.alreadyConfirmed] without a request. Skipped once `expires_at` has passed.
  /// One retry on a transport failure; if both attempts fail without a response, the decision id
  /// is not marked confirmed so a later call can retry.
  Future<ConfirmOutcome> confirm(Fill fill) async {
    if (_confirmed.contains(fill.decisionId) ||
        _inFlight.contains(fill.decisionId)) {
      return ConfirmOutcome.alreadyConfirmed;
    }
    final nowS = _now().millisecondsSinceEpoch ~/ 1000;
    if (nowS >= fill.expiresAt) return ConfirmOutcome.expiredOnDevice;
    _inFlight.add(fill.decisionId);
    try {
      final body = jsonEncode({'decision_id': fill.decisionId});
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          final response = await _client
              .post(_route('confirm'), headers: _requestHeaders(), body: body)
              .timeout(confirmTimeout);
          final decoded = _tryDecode(response.body);
          final outcome =
              decoded is Map<String, Object?> ? decoded['outcome'] : null;
          _confirmed.add(fill.decisionId);
          return ConfirmOutcome.fromBackend(outcome);
        } on TimeoutException {
          // The backend may have received it; a second send is safe (receipts are idempotent).
          continue;
        } on http.ClientException {
          continue;
        } catch (_) {
          return ConfirmOutcome.failed;
        }
      }
      return ConfirmOutcome.failed;
    } finally {
      _inFlight.remove(fill.decisionId);
    }
  }

  static Object? _tryDecode(String body) {
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  /// Closes the HTTP client if this instance created it or you are done with it.
  void close() => _client.close();
}
