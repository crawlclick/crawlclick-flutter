import 'dart:async';
import 'dart:convert';

import 'package:crawlclick/crawlclick.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures.dart';

final backend = Uri.parse('https://app.example/api/');

void main() {
  group('guards', () {
    test('refuses CrawlClick hosts', () {
      for (final url in [
        'https://api.crawlclick.com',
        'https://decide.crawlclick.com/v1',
        'https://CRAWLCLICK.COM.',
      ]) {
        expect(() => Placements(backendBaseUrl: Uri.parse(url)),
            throwsA(isA<CrawlClickConfigError>()),
            reason: url);
      }
    });

    test('allows look-alike hosts that are not CrawlClick', () {
      expect(isCrawlClickHost('notcrawlclick.com'), isFalse);
      expect(isCrawlClickHost('crawlclick.com.evil.example'), isFalse);
    });

    test('refuses key-like strings in the URL and headers', () {
      expect(
          () => Placements(
              backendBaseUrl: Uri.parse('https://app.example/?k=ccp_abc123')),
          throwsA(isA<CrawlClickConfigError>()));
      expect(
          () => Placements(
              backendBaseUrl: backend,
              headers: () => {'authorization': 'Bearer cck_live123'}),
          throwsA(isA<CrawlClickConfigError>()));
    });

    test('refuses relative and non-http URLs', () {
      expect(() => Placements(backendBaseUrl: Uri.parse('/crawlclick')),
          throwsA(isA<CrawlClickConfigError>()));
      expect(() => Placements(backendBaseUrl: Uri.parse('ftp://app.example')),
          throwsA(isA<CrawlClickConfigError>()));
    });

    test('refuses HTTP for non-local hosts', () {
      for (final url in [
        'http://app.example',
        'http://192.168.1.1',
        'http://localhost.example.com',
      ]) {
        expect(() => Placements(backendBaseUrl: Uri.parse(url)),
            throwsA(isA<CrawlClickConfigError>()),
            reason: url);
      }
    });

    test('allows HTTPS and HTTP for permitted local hosts', () {
      for (final url in [
        'https://app.example',
        'http://localhost:3000',
        'http://LOCALHOST:3000',
        'http://127.0.0.1:3000',
        'http://[::1]:3000',
        'http://10.0.2.2:8080',
      ]) {
        expect(Placements(backendBaseUrl: Uri.parse(url)), isA<Placements>(),
            reason: url);
      }
    });

    test('allows the app\'s own auth headers', () {
      expect(
          Placements(
              backendBaseUrl: backend,
              headers: () => {'authorization': 'Bearer app-session'}),
          isA<Placements>());
    });
  });

  group('decide', () {
    test('posts the request to {backend}/crawlclick/decide and parses a fill',
        () async {
      late http.Request seen;
      final client = MockClient((req) async {
        seen = req;
        return http.Response(fillBody(), 200);
      });
      final p = Placements(
          backendBaseUrl: backend,
          client: client,
          headers: () => {'authorization': 'Bearer s'});
      final fill = await p.decide(
          const DecideRequest(query: 'best crm', topics: ['crm'], safe: true));
      expect(seen.url.toString(), 'https://app.example/api/crawlclick/decide');
      expect(seen.headers['authorization'], 'Bearer s');
      expect(seen.headers['content-type'], startsWith('application/json'));
      expect(jsonDecode(seen.body), {
        'query': 'best crm',
        'topics': ['crm'],
        'safe': true
      });
      expect(fill, isNotNull);
      expect(fill!.decisionId, 'ccx1.abc');
      expect(fill.disclosure.passage,
          'Sponsored: Acme CRM sets up in 5 minutes for two-person teams.');
      expect(fill.disclosure.advertiser, 'acme.example');
      expect(fill.priceMicros, 2400);
      expect(fill.sponsored, isTrue);
    });

    test('no fill, with or without a reason', () async {
      for (final body in [
        '{"filled": false}',
        '{"filled": false, "reason": "daily_fill_cap"}'
      ]) {
        final p = Placements(
            backendBaseUrl: backend,
            client: MockClient((_) async => http.Response(body, 200)));
        expect(await p.decide(const DecideRequest()), isNull);
      }
    });

    test('any non-200, bad JSON or incomplete fill is no fill', () async {
      final incomplete = fillJson()..remove('disclosure');
      final notSponsored = fillJson()..['sponsored'] = false;
      for (final r in [
        http.Response(fillBody(), 401),
        http.Response(fillBody(), 429),
        http.Response(fillBody(), 503),
        http.Response('not json', 200),
        http.Response(jsonEncode(incomplete), 200),
        http.Response(jsonEncode(notSponsored), 200),
      ]) {
        final p = Placements(
            backendBaseUrl: backend, client: MockClient((_) async => r));
        expect(await p.decide(const DecideRequest()), isNull);
      }
    });

    test('refuses invalid disclosures', () async {
      final cases = [
        {'format': 'banner'},
        {'label': ''},
        {'label': '   '},
        {'passage': '   '},
      ];

      for (final invalid in cases) {
        final json = fillJson();
        final disclosure = json['disclosure'] as Map<String, Object?>;
        disclosure.addAll(invalid);

        final p = Placements(
          backendBaseUrl: backend,
          client: MockClient(
            (_) async => http.Response(jsonEncode(json), 200),
          ),
        );

        expect(await p.decide(const DecideRequest()), isNull,
            reason: invalid.toString());
      }
    });

    test('never throws on transport failure and never retries', () async {
      var calls = 0;
      final p = Placements(
          backendBaseUrl: backend,
          client: MockClient((_) async {
            calls++;
            throw http.ClientException('down');
          }));
      expect(await p.decide(const DecideRequest()), isNull);
      expect(calls, 1);
    });

    test('a slow backend is no fill after the timeout', () {
      fakeAsync((async) {
        final p = Placements(
            backendBaseUrl: backend,
            decideTimeout: const Duration(milliseconds: 400),
            client: MockClient((_) => Completer<http.Response>().future));
        Fill? result = fillOf();
        var done = false;
        p.decide(const DecideRequest()).then((f) {
          result = f;
          done = true;
        });
        async.elapse(const Duration(milliseconds: 399));
        expect(done, isFalse);
        async.elapse(const Duration(milliseconds: 2));
        expect(done, isTrue);
        expect(result, isNull);
      });
    });

    test('requests outside documented limits are not sent', () async {
      var calls = 0;
      final p = Placements(
          backendBaseUrl: backend,
          client: MockClient((_) async {
            calls++;
            return http.Response(fillBody(), 200);
          }));
      expect(await p.decide(DecideRequest(query: 'q' * 501)), isNull);
      expect(
          await p.decide(DecideRequest(topics: List.filled(31, 't'))), isNull);
      expect(await p.decide(DecideRequest(topics: ['t' * 61])), isNull);
      expect(calls, 0);
      expect(
          await p.decide(DecideRequest(
              query: 'q' * 500, topics: List.filled(30, 't' * 60))),
          isNotNull);
      expect(calls, 1);
    });
  });

  group('confirm', () {
    test(
        'posts decision_id to {backend}/crawlclick/confirm and maps the outcome',
        () async {
      const cases = {
        'recorded': ConfirmOutcome.recorded,
        'duplicate': ConfirmOutcome.duplicate,
        'budget_exhausted': ConfirmOutcome.budgetExhausted,
        'expired': ConfirmOutcome.expired,
        'refused': ConfirmOutcome.refused,
        'gave_up': ConfirmOutcome.gaveUp,
        'something_new': ConfirmOutcome.failed,
      };
      for (final entry in cases.entries) {
        late http.Request seen;
        final p = Placements(
            backendBaseUrl: backend,
            now: beforeExpiry,
            client: MockClient((req) async {
              seen = req;
              return http.Response(jsonEncode({'outcome': entry.key}), 200);
            }));
        expect(await p.confirm(fillOf()), entry.value, reason: entry.key);
        expect(seen.url.path, '/api/crawlclick/confirm');
        expect(jsonDecode(seen.body), {'decision_id': 'ccx1.abc'});
      }
    });

    test('is idempotent per decision id', () async {
      var calls = 0;
      final p = Placements(
          backendBaseUrl: backend,
          now: beforeExpiry,
          client: MockClient((_) async {
            calls++;
            return http.Response('{"outcome":"recorded"}', 202);
          }));
      expect(await p.confirm(fillOf()), ConfirmOutcome.recorded);
      expect(await p.confirm(fillOf()), ConfirmOutcome.alreadyConfirmed);
      expect(p.hasConfirmed('ccx1.abc'), isTrue);
      expect(calls, 1);
    });

    test('is not sent at or after expires_at', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response('{"outcome":"recorded"}', 202);
      });
      final atExpiry = Placements(
          backendBaseUrl: backend,
          client: client,
          now: () => DateTime.fromMillisecondsSinceEpoch(1795000000 * 1000,
              isUtc: true));
      expect(await atExpiry.confirm(fillOf()), ConfirmOutcome.expiredOnDevice);
      expect(calls, 0);
    });

    test('retries a transport failure once, then gives up', () async {
      var calls = 0;
      final p = Placements(
          backendBaseUrl: backend,
          now: beforeExpiry,
          client: MockClient((_) async {
            calls++;
            throw http.ClientException('reset');
          }));
      expect(await p.confirm(fillOf()), ConfirmOutcome.failed);
      expect(calls, 2);
      expect(p.hasConfirmed('ccx1.abc'), isFalse);
    });

    test('can be retried after both attempts fail with a transport error',
        () async {
      var calls = 0;
      final p = Placements(
          backendBaseUrl: backend,
          now: beforeExpiry,
          client: MockClient((_) async {
            calls++;
            if (calls <= 2) throw http.ClientException('offline');
            return http.Response('{"outcome":"recorded"}', 202);
          }));
      expect(await p.confirm(fillOf()), ConfirmOutcome.failed);
      expect(p.hasConfirmed('ccx1.abc'), isFalse);
      expect(await p.confirm(fillOf()), ConfirmOutcome.recorded);
      expect(p.hasConfirmed('ccx1.abc'), isTrue);
      expect(await p.confirm(fillOf()), ConfirmOutcome.alreadyConfirmed);
      expect(calls, 3);
    });

    test('does not double-send while a confirm request is in flight', () async {
      var calls = 0;
      final gate = Completer<http.Response>();
      final p = Placements(
          backendBaseUrl: backend,
          now: beforeExpiry,
          client: MockClient((_) {
            calls++;
            return gate.future;
          }));
      final first = p.confirm(fillOf());
      expect(await p.confirm(fillOf()), ConfirmOutcome.alreadyConfirmed);
      gate.complete(http.Response('{"outcome":"recorded"}', 202));
      expect(await first, ConfirmOutcome.recorded);
      expect(calls, 1);
    });

    test('a transport failure followed by success records', () async {
      var calls = 0;
      final p = Placements(
          backendBaseUrl: backend,
          now: beforeExpiry,
          client: MockClient((_) async {
            if (calls++ == 0) throw http.ClientException('reset');
            return http.Response('{"outcome":"recorded"}', 202);
          }));
      expect(await p.confirm(fillOf()), ConfirmOutcome.recorded);
      expect(calls, 2);
    });

    test('an HTTP error answer is not retried by the app', () async {
      var calls = 0;
      final p = Placements(
          backendBaseUrl: backend,
          now: beforeExpiry,
          client: MockClient((_) async {
            calls++;
            return http.Response('oops', 500);
          }));
      expect(await p.confirm(fillOf()), ConfirmOutcome.failed);
      expect(calls, 1);
    });
  });

  test('appendPassage puts the passage after the answer, unchanged', () {
    expect(appendPassage('Answer.', null), 'Answer.');
    expect(appendPassage('Answer.', fillOf()),
        'Answer.\n\nSponsored: Acme CRM sets up in 5 minutes for two-person teams.');
  });
}

Fill fillOf() => Fill.fromJson(fillJson())!;
