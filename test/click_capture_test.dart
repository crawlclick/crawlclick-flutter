import 'package:crawlclick/crawlclick.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const id = '3f9a0c4e1b7d42a8966e05c3d1f8ab27';

void main() {
  var now = DateTime.utc(2026, 12, 1);
  DateTime clock() => now;

  setUp(() => now = DateTime.utc(2026, 12, 1));

  test('isClickId accepts exactly 32 hex characters', () {
    expect(isClickId(id), isTrue);
    expect(isClickId(id.toUpperCase()), isTrue);
    expect(isClickId(id.substring(1)), isFalse);
    expect(isClickId('${id}0'), isFalse);
    expect(isClickId('g${id.substring(1)}'), isFalse);
  });

  test('captures cc_click from the docs landing URL shape', () async {
    final capture = ClickCapture(InMemoryClickStore(), now: clock);
    final got = await capture
        .capture(Uri.parse('https://shop.example/p?ref=ai&cc_click=$id#top'));
    expect(got, id);
    expect(await capture.pending(maxAge: const Duration(days: 30)), id);
  });

  test('ignores links without a valid cc_click and keeps the earlier one',
      () async {
    final capture = ClickCapture(InMemoryClickStore(), now: clock);
    await capture.capture(Uri.parse('https://shop.example/?cc_click=$id'));
    expect(await capture.capture(Uri.parse('https://shop.example/')), isNull);
    expect(
        await capture
            .capture(Uri.parse('https://shop.example/?cc_click=nothex')),
        isNull);
    expect(await capture.pending(maxAge: const Duration(days: 1)), id);
  });

  test('trims surrounding whitespace, as the API does', () async {
    final capture = ClickCapture(InMemoryClickStore(), now: clock);
    expect(
        await capture
            .capture(Uri.parse('https://shop.example/?cc_click=%20$id%20')),
        id);
  });

  test('the latest click wins', () async {
    final capture = ClickCapture(InMemoryClickStore(), now: clock);
    const other = '00000000000000000000000000000001';
    await capture.capture(Uri.parse('https://shop.example/?cc_click=$id'));
    await capture.capture(Uri.parse('https://shop.example/?cc_click=$other'));
    expect(await capture.pending(maxAge: const Duration(days: 1)), other);
  });

  test('a click older than the attribution window is cleared', () async {
    final store = InMemoryClickStore();
    final capture = ClickCapture(store, now: clock);
    await capture.capture(Uri.parse('https://shop.example/?cc_click=$id'));
    now = now.add(const Duration(days: 7, seconds: 1));
    expect(await capture.pending(maxAge: const Duration(days: 7)), isNull);
    expect(await store.read(), isNull);
  });

  test('consume returns the click once', () async {
    final capture = ClickCapture(InMemoryClickStore(), now: clock);
    await capture.capture(Uri.parse('https://shop.example/?cc_click=$id'));
    expect(await capture.consume(maxAge: const Duration(days: 1)), id);
    expect(await capture.consume(maxAge: const Duration(days: 1)), isNull);
  });

  test('SharedPreferencesClickStore round-trips and clears', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SharedPreferencesClickStore();
    final capture = ClickCapture(store, now: clock);
    await capture.capture(Uri.parse('https://shop.example/?cc_click=$id'));
    final read = await store.read();
    expect(read!.clickId, id);
    expect(read.capturedAt, now);
    await store.clear();
    expect(await store.read(), isNull);
  });

  test('SharedPreferencesClickStore ignores a tampered value', () async {
    SharedPreferences.setMockInitialValues(
        {'crawlclick.cc_click': 'bad', 'crawlclick.cc_click_at': 1});
    expect(await SharedPreferencesClickStore().read(), isNull);
  });
}
