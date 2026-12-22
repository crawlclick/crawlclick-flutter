import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'fill.dart';
import 'placements.dart';

// "Shown" is a client decision: the API only requires that you confirm what you showed. This SDK
// defines shown as at least half the passage on screen for at least one continuous second, so a
// placement scrolled past in a flash, or built off screen in a lazy list, is never confirmed.
//
// Visibility comes from `visibility_detector` (maintained by the Flutter team at google.dev). It
// computes the visible fraction from the render tree's clip and paint bounds, which handles
// scrolling, nested scrollables, pages and route changes. A ScrollNotification check would miss
// everything that is not a scroll, and a hand-written RenderObject would re-implement the same
// clip walk this package already ships and tests.

/// Puts the passage after an answer as its own paragraph, unchanged, for plain-text output.
String appendPassage(String answer, Fill? fill) =>
    fill == null ? answer : '$answer\n\n${fill.disclosure.passage}';

/// Shows a fill's `disclosure.passage` exactly as written and confirms it once it has been seen.
///
/// Place it after your answer, visibly apart from it. The text is never truncated, ellipsised,
/// translated or restyled into your answer: the word "Sponsored" is part of the sentence.
class SponsoredPassage extends StatefulWidget {
  /// Creates the passage for [fill].
  ///
  /// When [placements] is given, the widget calls [Placements.confirm] once the passage has been
  /// at least [minVisibleFraction] visible for [minVisibleDuration], and reports the result to
  /// [onConfirmed]. When [onOpenLanding] is given, tapping the passage calls it with the fill's
  /// landing URL; open it with your own launcher.
  const SponsoredPassage({
    super.key,
    required this.fill,
    this.placements,
    this.onConfirmed,
    this.onOpenLanding,
    this.style,
    this.minVisibleFraction = 0.5,
    this.minVisibleDuration = const Duration(seconds: 1),
  });

  /// The placement to show.
  final Fill fill;

  /// Confirms the placement once shown. Null leaves confirming to you.
  final Placements? placements;

  /// Called with the confirm outcome.
  final ValueChanged<ConfirmOutcome>? onConfirmed;

  /// Called with the landing URL when the passage is tapped.
  final ValueChanged<Uri>? onOpenLanding;

  /// Text style. Typography and colour are yours; the words are not.
  final TextStyle? style;

  /// Fraction of the passage that must be on screen.
  final double minVisibleFraction;

  /// How long it must stay on screen.
  final Duration minVisibleDuration;

  @override
  State<SponsoredPassage> createState() => _SponsoredPassageState();
}

class _SponsoredPassageState extends State<SponsoredPassage> {
  Timer? _timer;
  bool _fired = false;

  @override
  void didUpdateWidget(SponsoredPassage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fill.decisionId != widget.fill.decisionId) {
      _timer?.cancel();
      _timer = null;
      _fired = false;
    }
  }

  void _onVisibility(VisibilityInfo info) {
    if (_fired || widget.placements == null) return;
    if (info.visibleFraction >= widget.minVisibleFraction) {
      _timer ??= Timer(widget.minVisibleDuration, _confirm);
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _confirm() async {
    _timer = null;
    final placements = widget.placements;
    if (_fired || placements == null || !mounted) return;
    _fired = true;
    final outcome = await placements.confirm(widget.fill);
    widget.onConfirmed?.call(outcome);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fill = widget.fill;
    Widget text = Text(
      fill.disclosure.passage,
      style: widget.style,
      softWrap: true,
      overflow: TextOverflow.visible,
      maxLines: null,
    );
    final open = widget.onOpenLanding;
    final landing = Uri.tryParse(fill.landingUrl);
    if (open != null && landing != null) {
      text = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => open(landing),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: text,
          ),
        ),
      );
    }
    return VisibilityDetector(
      key: ValueKey<String>('crawlclick-passage-${fill.decisionId}'),
      onVisibilityChanged: _onVisibility,
      child: Semantics(
        container: true,
        link: open != null,
        child: text,
      ),
    );
  }
}
