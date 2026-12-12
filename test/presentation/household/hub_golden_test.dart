import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';

/// Operating systems with their own goldens, as for the shell goldens: run
/// `flutter test --update-goldens` on both (Linux in WSL on Windows) after
/// an intended UI change.
const Set<String> goldenPlatforms = {'linux', 'windows'};

void main() {
  testWidgets('the hub "Hộ và Cài đặt" compact light golden', (tester) async {
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      location: '/household',
    );
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/household_hub_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('the hub "Hộ và Cài đặt" expanded light golden', (tester) async {
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      location: '/household',
      size: const Size(1280, 800),
    );
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/${Platform.operatingSystem}/hub_expanded.png'),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
