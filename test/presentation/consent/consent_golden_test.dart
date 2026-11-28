import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_consent_repository.dart';

/// Operating systems with their own goldens, as for the sign-in golden: run
/// `flutter test --update-goldens` on both (Linux in WSL on Windows) after
/// an intended UI change.
const Set<String> goldenPlatforms = {'linux', 'windows'};

void main() {
  testWidgets('S2 compact light golden', (tester) async {
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      consent: FakeConsentRepository.none(),
    );
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/consent_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
