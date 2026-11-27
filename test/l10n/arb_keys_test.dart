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
}
