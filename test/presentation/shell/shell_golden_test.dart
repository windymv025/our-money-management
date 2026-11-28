import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/shell_harness.dart';

/// Operating systems with their own shell goldens: text anti-aliasing
/// differs between the Windows (local, gate) and Linux (CI) renderers, as
/// for the theme goldens. After an intended UI change run
/// `flutter test --update-goldens` on both (Linux in WSL on Windows).
const Set<String> goldenPlatforms = {'linux', 'windows'};

void main() {
  for (final (name, size) in [
    ('shell_compact', compactSize),
    ('shell_expanded', expandedSize),
  ]) {
    testWidgets('$name golden', (tester) async {
      await pumpShell(tester, size: size);
      expect(tester.takeException(), isNull);

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  }
}
