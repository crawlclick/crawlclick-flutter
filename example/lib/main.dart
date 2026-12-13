import 'package:crawlclick/crawlclick.dart';
import 'package:flutter/widgets.dart';

/// Your own backend, which holds the CrawlClick keys. Never a crawlclick.com URL.
const backendUrl =
    String.fromEnvironment('BACKEND_URL', defaultValue: 'http://10.0.2.2:8787');

void main() => runApp(const ExampleApp());

/// A minimal chat screen with one answer and, when there is a fill, its sponsored passage.
class ExampleApp extends StatefulWidget {
  /// Creates the app.
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  final placements = Placements(backendBaseUrl: Uri.parse(backendUrl));
  final clicks = ClickCapture(SharedPreferencesClickStore());
  static const answer =
      'For two people, pick a CRM with a free tier and a shared inbox, so both of you see every '
      'customer email.';
  Fill? fill;
  String status = 'Asking your backend for a placement…';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // An advertiser app would call this from its deep-link handler with the opened URL.
    await clicks.capture(Uri.parse(
        'https://shop.example/p?cc_click=3f9a0c4e1b7d42a8966e05c3d1f8ab27'));
    final result = await placements.decide(
      const DecideRequest(
          query: 'best crm for a two-person startup', topics: ['crm']),
    );
    if (!mounted) return;
    setState(() {
      fill = result;
      status = result == null
          ? 'No placement (no fill, timeout or backend down).'
          : '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final current = fill;
    return WidgetsApp(
      color: const Color(0xFF1F6FEB),
      builder: (context, _) => DefaultTextStyle(
        style: const TextStyle(
            fontSize: 16, color: Color(0xFF111111), height: 1.4),
        child: Container(
          color: const Color(0xFFFFFFFF),
          padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(answer),
              const SizedBox(height: 16),
              if (current != null)
                // Its own paragraph, below the answer, visibly apart from it.
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFDDDDDD)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SponsoredPassage(
                    fill: current,
                    placements: placements,
                    onConfirmed: (o) =>
                        setState(() => status = 'Confirm: ${o.name}'),
                    onOpenLanding: (url) =>
                        setState(() => status = 'Open $url with your launcher'),
                  ),
                ),
              const SizedBox(height: 16),
              Text(status,
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF666666))),
            ],
          ),
        ),
      ),
    );
  }
}
