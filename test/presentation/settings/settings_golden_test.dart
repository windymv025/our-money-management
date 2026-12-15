import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_user_settings_repository.dart';

/// Operating systems with their own goldens, as for the shell goldens: run
/// `flutter test --update-goldens` on both (Linux in WSL on Windows) after
/// an intended UI change.
const Set<String> goldenPlatforms = {'linux', 'windows'};

void main() {
  for (final (name, brightness, size) in [
    ('settings_compact_dark', Brightness.dark, const Size(360, 800)),
    ('settings_expanded', Brightness.light, const Size(1280, 800)),
  ]) {
    testWidgets('S34 golden $name', (tester) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        settings: FakeUserSettingsRepository(),
        location: '/household/settings',
        brightness: brightness,
        size: size,
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  }

  testWidgets('S34 compact light golden', (tester) async {
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      settings: FakeUserSettingsRepository(),
      location: '/household/settings',
    );
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/settings_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
