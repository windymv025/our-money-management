import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> _messageKeys(String path) {
  final json =
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return json.keys.where((key) => !key.startsWith('@')).toSet();
}

void main() {
  test('app_en.arb has exactly the message keys of app_vi.arb', () {
    final vi = _messageKeys('lib/l10n/app_vi.arb');
    final en = _messageKeys('lib/l10n/app_en.arb');

    expect(vi, isNotEmpty);
    expect(en, vi);
  });

  test('the event strings never say profit or loss (Epic 15)', () {
    // Whole words only: "lỗi" (error) is fine, "lỗ" (loss) is not.
    final banned = RegExp(
      r'(^|[^\p{L}])(lời|lỗ|lãi|profit|loss)($|[^\p{L}])',
      caseSensitive: false,
      unicode: true,
    );
    for (final language in ['vi', 'en']) {
      final json = jsonDecode(
        File('lib/l10n/app_$language.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      final eventKeys = json.keys.where(
        (key) => key.startsWith('events') || key == 'navEvents',
      );
      expect(eventKeys, isNotEmpty);
      for (final key in eventKeys) {
        expect(
          banned.hasMatch('${json[key]}'),
          isFalse,
          reason: '$language $key says profit or loss',
        );
      }
    }
  });
}
