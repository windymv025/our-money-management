import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/common/text_width_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  double width(
    TextWidthCache cache,
    String text, {
    TextScaler scaler = TextScaler.noScaling,
  }) => cache.widthOf(
    text,
    const TextStyle(fontSize: 14),
    textScaler: scaler,
    textDirection: TextDirection.ltr,
  );

  test('measures a text once and gives the same width after', () {
    final cache = TextWidthCache();
    final first = width(cache, '1.500.000 ₫');
    expect(width(cache, '1.500.000 ₫'), first);
    expect(cache.measures, 1);
  });

  test('another text size is another entry', () {
    final cache = TextWidthCache();
    final normal = width(cache, 'Chợ');
    final large = width(cache, 'Chợ', scaler: const TextScaler.linear(2));
    expect(large, greaterThan(normal));
    expect(cache.measures, 2);
  });

  test('holds at most its capacity and drops the least recently used', () {
    final cache = TextWidthCache(capacity: 3);
    for (final text in ['a', 'b', 'c']) {
      width(cache, text);
    }
    width(cache, 'a');
    width(cache, 'd');
    expect(cache.length, 3);
    final before = cache.measures;
    width(cache, 'a');
    expect(cache.measures, before);
    width(cache, 'b');
    expect(cache.measures, before + 1);
  });

  test('clear forgets every width', () {
    final cache = TextWidthCache();
    width(cache, 'a');
    cache.clear();
    expect(cache.length, 0);
  });
}
