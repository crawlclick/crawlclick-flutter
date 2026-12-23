import 'package:crawlclick/crawlclick.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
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

/// Hosts a widget inside a themed [MaterialApp] for contrast and guideline checks.
Widget wrapMaterial(Widget child, {required ThemeData theme}) => MaterialApp(
      theme: theme,
      home: Scaffold(body: Center(child: child)),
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

  testWidgets(
      'exposes full passage semantics label and flags link only when tappable',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(wrap(SponsoredPassage(fill: fill())));
      final plainSemantics = tester.getSemantics(find.text(passage));
      expect(
        plainSemantics,
        matchesSemantics(label: passage, isLink: false),
      );

      await tester.pumpWidget(
        wrap(SponsoredPassage(fill: fill(), onOpenLanding: (_) {})),
      );
      final linkSemantics = tester.getSemantics(find.text(passage));
      expect(
        linkSemantics,
        matchesSemantics(
          label: passage,
          isLink: true,
          hasTapAction: true,
        ),
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('tappable passage meets Android and iOS tap-target guidelines',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        wrap(
          Align(
            alignment: Alignment.topLeft,
            child: SponsoredPassage(fill: fill(), onOpenLanding: (_) {}),
          ),
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    } finally {
      handle.dispose();
    }
  });

  testWidgets('meets text contrast guideline in default light and dark themes',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        wrapMaterial(SponsoredPassage(fill: fill()), theme: ThemeData.light()),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await tester.pumpWidget(
        wrapMaterial(SponsoredPassage(fill: fill()), theme: ThemeData.dark()),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    } finally {
      handle.dispose();
    }
  });

  testWidgets('lays out full passage at 2.0x text scale in a narrow box',
      (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2.0),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 140,
              child: SponsoredPassage(fill: fill()),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text(passage), findsOneWidget);
    final box = tester.renderObject<RenderBox>(find.byType(SponsoredPassage));
    expect(box.size.width, lessThanOrEqualTo(140));
    expect(box.size.height, greaterThan(48));
  });
}
