import 'dart:convert';

/// The fill example from contracts/decision-api.md, with a configurable expiry.
Map<String, Object?> fillJson(
        {int expiresAt = 1795000000, String decisionId = 'ccx1.abc'}) =>
    {
      'filled': true,
      'decision_id': decisionId,
      'expires_at': expiresAt,
      'sponsored': true,
      'disclosure': {
        'format': 'inline_prefix',
        'label': 'Sponsored',
        'passage':
            'Sponsored: Acme CRM sets up in 5 minutes for two-person teams.',
        'advertiser': 'acme.example',
      },
      'campaign_id': 'acme',
      'creative_id': 'acme-1',
      'landing_url': 'https://acme.example/crm',
      'price_micros': 2400,
      'marker': 'acme-crm',
    };

String fillBody({int expiresAt = 1795000000, String decisionId = 'ccx1.abc'}) =>
    jsonEncode(fillJson(expiresAt: expiresAt, decisionId: decisionId));

/// A fixed clock before the fixture's expiry.
DateTime beforeExpiry() =>
    DateTime.fromMillisecondsSinceEpoch(1794999000 * 1000, isUtc: true);
