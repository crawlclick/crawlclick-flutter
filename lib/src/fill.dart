// Models mirror `contracts/decision-api.md` in api-crawlclick-com exactly. Money is integer
// micro-dollars (`int` is 64-bit on every platform Flutter targets except the web, where it is a
// double with 53 bits of integer precision — far above any price).

/// A request for a placement. Every field is optional, as on `/v1/decide`.
class DecideRequest {
  /// Creates a request.
  const DecideRequest({this.query, this.topics, this.url, this.safe});

  /// The question being answered, at most 500 characters.
  final String? query;

  /// Up to 30 topics, each at most 60 characters.
  final List<String>? topics;

  /// Your own reference to where the answer appears.
  final String? url;

  /// `false` keeps campaigns that exclude unsafe contexts out.
  final bool? safe;

  /// Maximum `query` length the decision API accepts.
  static const int maxQueryLength = 500;

  /// Maximum number of topics.
  static const int maxTopics = 30;

  /// Maximum length of one topic.
  static const int maxTopicLength = 60;

  /// Whether the request is within the decision API's documented limits. A request outside them
  /// would get `400 bad_request`, so [Placements.decide] does not send it.
  bool get isWithinLimits {
    if ((query?.length ?? 0) > maxQueryLength) return false;
    final t = topics;
    if (t != null &&
        (t.length > maxTopics || t.any((x) => x.length > maxTopicLength))) {
      return false;
    }
    return true;
  }

  /// The JSON body, omitting unset fields.
  Map<String, Object> toJson() => {
        if (query != null) 'query': query!,
        if (topics != null) 'topics': topics!,
        if (url != null) 'url': url!,
        if (safe != null) 'safe': safe!,
      };
}

/// How a fill must be disclosed. `format` is always `inline_prefix` and `label` always
/// `Sponsored`; `passage` already begins with the label.
class Disclosure {
  /// Creates a disclosure.
  const Disclosure({
    required this.format,
    required this.label,
    required this.passage,
    required this.advertiser,
  });

  /// Always `inline_prefix`: the label is inside the sentence.
  final String format;

  /// Always `Sponsored`.
  final String label;

  /// The sentence to show, unchanged, e.g. `Sponsored: Acme CRM sets up in 5 minutes…`.
  final String passage;

  /// Who is paying: the landing URL's host, lower-cased, without `www.`.
  final String advertiser;
}

/// A placement CrawlClick filled. Show [disclosure.passage] verbatim, then confirm it.
class Fill {
  /// Creates a fill.
  const Fill({
    required this.decisionId,
    required this.expiresAt,
    required this.disclosure,
    required this.campaignId,
    required this.creativeId,
    required this.landingUrl,
    required this.priceMicros,
    required this.marker,
  });

  /// Opaque id (`ccx1.…`) to confirm. Treat as an opaque string.
  final String decisionId;

  /// Unix seconds after which the placement can no longer be confirmed.
  final int expiresAt;

  /// Always true for a fill.
  bool get sponsored => true;

  /// What to show and how.
  final Disclosure disclosure;

  /// The advertiser's campaign id.
  final String campaignId;

  /// The creative id.
  final String creativeId;

  /// Where the placement links to.
  final String landingUrl;

  /// The cleared price in micro-dollars (1 USD = 1 000 000).
  final int priceMicros;

  /// The creative's marker.
  final String marker;

  /// Parses a `/v1/decide` 200 body. Returns null for `{"filled": false}` and for anything that is
  /// not a complete, sponsored fill — an incomplete fill cannot be disclosed, so it is no fill.
  static Fill? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    if (json['filled'] != true || json['sponsored'] != true) return null;
    final d = json['disclosure'];
    if (d is! Map<String, Object?>) return null;
    final decisionId = json['decision_id'];
    final expiresAt = json['expires_at'];
    final format = d['format'];
    final label = d['label'];
    final passage = d['passage'];
    final advertiser = d['advertiser'];
    final campaignId = json['campaign_id'];
    final creativeId = json['creative_id'];
    final landingUrl = json['landing_url'];
    final price = json['price_micros'];
    final marker = json['marker'];
    if (decisionId is! String || decisionId.isEmpty) return null;
    if (expiresAt is! int) return null;
    if (format is! String ||
        format != 'inline_prefix' ||
        label is! String ||
        label.trim().isEmpty ||
        passage is! String ||
        passage.trim().isEmpty) {
      return null;
    }
    if (advertiser is! String) return null;
    if (campaignId is! String ||
        creativeId is! String ||
        landingUrl is! String) {
      return null;
    }
    if (price is! int || marker is! String) return null;
    return Fill(
      decisionId: decisionId,
      expiresAt: expiresAt,
      disclosure: Disclosure(
          format: format,
          label: label,
          passage: passage,
          advertiser: advertiser),
      campaignId: campaignId,
      creativeId: creativeId,
      landingUrl: landingUrl,
      priceMicros: price,
      marker: marker,
    );
  }
}

/// What happened to a confirm. The first six are the backend's `outcome` values (the reference
/// backend's receipt outcomes); the rest are decided on the device.
enum ConfirmOutcome {
  /// Recorded as a billable serve.
  recorded,

  /// Already confirmed; nothing more happened.
  duplicate,

  /// The campaign ran out of budget before the receipt arrived; not billed.
  budgetExhausted,

  /// Past `expires_at` when the receipt arrived.
  expired,

  /// Refused (bad signature, not your decision, invalid decision).
  refused,

  /// The backend retried until close to `expires_at` and gave up.
  gaveUp,

  /// This app already sent a confirm for the decision; not sent again.
  alreadyConfirmed,

  /// Not sent: `expires_at` had passed on the device clock.
  expiredOnDevice,

  /// The backend could not be reached, or answered something unrecognised.
  failed;

  /// Maps the backend's `outcome` string.
  static ConfirmOutcome fromBackend(Object? value) => switch (value) {
        'recorded' => recorded,
        'duplicate' => duplicate,
        'budget_exhausted' => budgetExhausted,
        'expired' => expired,
        'refused' => refused,
        'gave_up' => gaveUp,
        _ => failed,
      };
}
