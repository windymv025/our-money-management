import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/accounts/account.dart';

import '../../support/fake_connectivity_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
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

  // Story 2.8: light, Vietnamese, offline, with 2 changes waiting to sync.
  testWidgets('home_offline_compact golden', (tester) async {
    await pumpShell(
      tester,
      connectivity: FakeConnectivityService.offline(),
      pendingChanges: MemoryPendingChangesRepository(
        count: 2,
        householdId: testHouseholdId,
      ),
    );
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/home_offline_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  // Story 4.15: Home on an expanded window, two columns, the balances on
  // the right with their groups open.
  testWidgets('home_expanded golden', (tester) async {
    final server = MemoryLedgerServer();
    seedGroup(
      server,
      accountGroup('G', name: 'Ngân hàng', defaultForType: AccountType.bank),
    );
    seedAccount(
      server,
      account(
        'T',
        name: 'Techcombank',
        groupId: 'G',
        initialBalance: vnd(1000000),
      ),
    );
    await pumpShell(
      tester,
      size: expandedSize,
      households: FakeHouseholdRepository.owner(),
      ledger: MemoryLedgerBackend(server),
    );
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/home_expanded.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
