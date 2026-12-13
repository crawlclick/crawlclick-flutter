import 'package:crawlclick/crawlclick.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'fixtures.dart';

const passage =
    'Sponsored: Acme CRM sets up in 5 minutes for two-person teams.';

class Harness {
  int confirms = 0;
  final outcomes = <ConfirmOutcome>[];
  late final Placements placements = Placements(
    backendBaseUrl: Uri.parse('https://app.example'),
    now: beforeExpiry,
    client: MockClient((_) async {
      confirms++;
      return http.Response('{"outcome":"recorded"}', 202);
    }),
  );
}

Fill fill() => Fill.fromJson(fillJson())!;

/// Hosts a widget without depending on a design library.
Widget wrap(Widget child) => MediaQuery(
      data: const MediaQueryData(size: Size(800, 600)),
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    );

/// Lets the confirm's HTTP future (a real microtask chain in MockClient) complete.
Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
}

void main() {
  setUp(() =>
      VisibilityDetectorController.instance.updateInterval = Duration.zero);

  testWidgets('renders the passage verbatim, never truncated', (tester) async {
    await tester.pumpWidget(
        wrap(SizedBox(width: 80, child: SponsoredPassage(fill: fill()))));
    final text = tester.widget<Text>(find.text(passage));
    expect(text.data, passage);
    expect(text.maxLines, isNull);
    expect(text.overflow, TextOverflow.visible);
    expect(text.softWrap, isTrue);
  });

  testWidgets('confirms once after one second visible', (tester) async {
    final h = Harness();
    await tester.pumpWidget(wrap(
      SponsoredPassage(
          fill: fill(), placements: h.placements, onConfirmed: h.outcomes.add),
    ));
    await tester.pump(const Duration(milliseconds: 999));
    await settle(tester);
    expect(h.confirms, 0);
    await tester.pump(const Duration(milliseconds: 2));
    await settle(tester);
    expect(h.confirms, 1);
    expect(h.outcomes, [ConfirmOutcome.recorded]);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect(h.confirms, 1);
  });

  testWidgets('a placement scrolled away before one second is not confirmed',
      (tester) async {
    final h = Harness();
    final controller = ScrollController();
    await tester.pumpWidget(wrap(ListView(controller: controller, children: [
      SponsoredPassage(fill: fill(), placements: h.placements),
      const SizedBox(height: 5000),
    ])));
    await tester.pump(const Duration(milliseconds: 500));
    controller.jumpTo(3000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(h.confirms, 0);
  });

  testWidgets(
      'a placement below the fold is confirmed only after it is scrolled into view',
      (tester) async {
    final h = Harness();
    final controller = ScrollController();
    await tester.pumpWidget(wrap(ListView(controller: controller, children: [
      const SizedBox(height: 1000),
      SponsoredPassage(fill: fill(), placements: h.placements),
      const SizedBox(height: 1000),
    ])));
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(h.confirms, 0);
    controller.jumpTo(800);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1001));
    await settle(tester);
    expect(h.confirms, 1);
  });

  testWidgets(
      'without placements it never confirms; tapping opens the landing URL',
      (tester) async {
    Uri? opened;
    await tester.pumpWidget(
        wrap(SponsoredPassage(fill: fill(), onOpenLanding: (u) => opened = u)));
    await tester.tap(find.text(passage));
    expect(opened, Uri.parse('https://acme.example/crm'));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('removing it before the second elapses cancels the confirm',
      (tester) async {
    final h = Harness();
    await tester.pumpWidget(
        wrap(SponsoredPassage(fill: fill(), placements: h.placements)));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(wrap(const SizedBox()));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(h.confirms, 0);
  });
}
