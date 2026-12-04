import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';

import '../../support/auth_harness.dart';

/// Operating systems with their own goldens, as for S1: run
/// `flutter test --update-goldens` on both (Linux in WSL on Windows) after
/// an intended UI change.
const Set<String> goldenPlatforms = {'linux', 'windows'};

void main() {
  testWidgets('S8 signed out, compact light golden', (tester) async {
    await pumpAuthApp(tester, isWeb: true, location: AppRoutes.deleteAccount);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/public_delete_account_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
