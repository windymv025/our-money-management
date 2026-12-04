import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/create_household_screen.dart';
import 'package:our_money/presentation/household/household_exit_gate.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/services/home_screen_hint_service.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_home_screen_hint_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_local_data_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/sync_issues_fixtures.dart';

/// Operating systems with their own goldens: run `flutter test
/// --update-goldens` on both (Linux in WSL on Windows) after an intended UI
/// change.
const Set<String> _goldenPlatforms = {'linux', 'windows'};

/// ID of a household newer than [testHouseholdId], so the app opens it.
const String _newerId = '019b0000-0000-7000-8000-000000000001';

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  /// The whole app (the gate sits in its builder), signed in, on Home of
  /// [households].
  Future<void> pumpApp(
    WidgetTester tester,
    FakeHouseholdRepository households, {
    FakeLocalDataRepository? localData,
    MemoryPendingChangesRepository? pendingChanges,
    HomeScreenHintService? homeScreenHint,
    SyncIssuesRepository? syncIssues,
    FakeFileSharer? fileSharer,
    Locale locale = fallbackLocale,
    double textScale = 1,
  }) async {
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      households: households,
      fileSharer: fileSharer,
      localData: localData,
      pendingChanges: pendingChanges,
      syncIssues: syncIssues,
      homeScreenHint: homeScreenHint,
      locale: locale,
      textScale: textScale,
    );
  }

  /// Ends the user's membership of [householdId] on the server.
  Future<void> end(
    WidgetTester tester,
    FakeHouseholdRepository households,
    String householdId, {
    MemberStatus status = MemberStatus.removed,
  }) async {
    households
      ..statuses[householdId] = status
      ..emit(households.households!);
    await tester.pumpAndSettle();
  }

  testWidgets('a membership that ends while open: "Bạn không còn trong Hộ '
      'Nhà Minh" instead of the app', (tester) async {
    final households = FakeHouseholdRepository.owner();
    final localData = FakeLocalDataRepository();
    await pumpApp(tester, households, localData: localData);
    expect(find.byType(AppShell), findsOneWidget);

    await end(tester, households, testHouseholdId);

    expect(find.text(vi.householdExitTitle(testHouseholdName)), findsOneWidget);
    expect(find.text(vi.householdExitBody), findsOneWidget);
    expect(find.text(vi.householdExitConfirm), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(localData.clears, 0);
  });

  testWidgets('a household never shown here: "Bạn không còn trong một Hộ"', (
    tester,
  ) async {
    final households = FakeHouseholdRepository.owner()
      ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Nhà mới')]);
    await pumpApp(tester, households);

    await end(tester, households, testHouseholdId, status: MemberStatus.left);

    expect(find.text(vi.householdExitTitleUnnamed), findsOneWidget);
    expect(find.textContaining(testHouseholdName), findsNothing);
  });

  testWidgets('"Đã hiểu": the cleaning screen with the pending count; once '
      'it is 0, the device is cleared and the app opens S3', (tester) async {
    final households = FakeHouseholdRepository.owner();
    final localData = FakeLocalDataRepository();
    final pending = MemoryPendingChangesRepository(count: 2);
    await pumpApp(
      tester,
      households,
      localData: localData,
      pendingChanges: pending,
    );
    await end(tester, households, testHouseholdId);

    await tester.tap(find.text(vi.householdExitConfirm));
    await tester.pump();
    await tester.pump();

    expect(find.text(vi.householdExitCleaning), findsOneWidget);
    expect(find.text(vi.pendingSyncCount(2)), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(localData.clears, 0);

    pending.count = 0;
    await tester.pumpAndSettle();

    expect(localData.clears, 1);
    expect(find.byType(HouseholdExitGate), findsOneWidget);
    expect(find.text(vi.householdExitCleaning), findsNothing);
    expect(find.byType(CreateHouseholdScreen), findsOneWidget);
  });

  testWidgets('nothing pending: no count line', (tester) async {
    final households = FakeHouseholdRepository.owner();
    final pending = MemoryPendingChangesRepository(count: 1);
    await pumpApp(tester, households, pendingChanges: pending);
    await end(tester, households, testHouseholdId);
    await tester.tap(find.text(vi.householdExitConfirm));
    await tester.pump();
    expect(find.text(vi.pendingSyncCount(1)), findsOneWidget);

    // The count reaches 0 only as the device is cleared.
    pending.count = 0;
    await tester.pumpAndSettle();
    expect(find.textContaining(vi.pendingSyncCount(1)), findsNothing);
  });

  testWidgets('in English', (tester) async {
    final households = FakeHouseholdRepository.owner();
    await pumpApp(tester, households, locale: const Locale('en'));
    await end(tester, households, testHouseholdId);

    expect(find.text(en.householdExitTitle(testHouseholdName)), findsOneWidget);
    expect(find.text(en.householdExitBody), findsOneWidget);
    expect(find.text(en.householdExitConfirm), findsOneWidget);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('200% text at 360 in $locale: neither screen overflows', (
      tester,
    ) async {
      final l10n = locale.languageCode == 'en' ? en : vi;
      final households = FakeHouseholdRepository.owner();
      await pumpApp(
        tester,
        households,
        locale: locale,
        textScale: 2,
        pendingChanges: MemoryPendingChangesRepository(count: 3),
      );
      await end(tester, households, testHouseholdId);
      expect(tester.takeException(), isNull);
      final confirm = find.text(l10n.householdExitConfirm);
      await tester.ensureVisible(confirm);
      expect(confirm.hitTestable(), findsOneWidget);

      await tester.tap(confirm);
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text(l10n.pendingSyncCount(3)), findsOneWidget);
    });
  }

  testWidgets('changes of that household waiting: the notice says how many '
      'go, its only button "Bỏ 2 thay đổi" drops them; the cleaning then '
      'waits for the other households', (tester) async {
    final households = FakeHouseholdRepository.owner();
    final localData = FakeLocalDataRepository();
    final pending = MemoryPendingChangesRepository(
      count: 2,
      householdId: testHouseholdId,
    )..setCount(MemoryPendingChangesRepository.someHousehold, 1);
    await pumpApp(
      tester,
      households,
      localData: localData,
      pendingChanges: pending,
    );
    await end(tester, households, testHouseholdId);

    expect(find.text(vi.householdExitPendingBody(2)), findsOneWidget);
    expect(find.text(vi.householdExitDiscard(2)), findsOneWidget);
    expect(vi.householdExitDiscard(2), 'Bỏ 2 thay đổi');
    expect(find.text(vi.householdExitConfirm), findsNothing);
    expect(find.byType(FilledButton), findsOneWidget);

    await tester.tap(find.text(vi.householdExitDiscard(2)));
    await tester.pump();
    await tester.pump();

    expect(pending.discards, [testHouseholdId]);
    expect(find.text(vi.householdExitCleaning), findsOneWidget);
    expect(find.text(vi.pendingSyncCount(1)), findsOneWidget);
    expect(localData.clears, 0);

    pending.setCount(MemoryPendingChangesRepository.someHousehold, 0);
    await tester.pumpAndSettle();
    expect(localData.clears, 1);
  });

  testWidgets('changes kept: "Xuất ra file" next to "Bỏ" shares an .xlsx of '
      'every unsynced transaction of that household, accounts by ID, and '
      'drops nothing (Story 5.1)', (tester) async {
    final households = FakeHouseholdRepository.owner();
    final pending = MemoryPendingChangesRepository(
      count: 2,
      householdId: testHouseholdId,
    );
    pending.unsyncedTransactions[testHouseholdId] = [
      expense('t1', amount: vnd(1000), account: owned('acc-1')),
      expense('t2', amount: vnd(2000), deletedAt: testNow.toUtc()),
      income('t3', amount: vnd(3000)),
    ];
    final sharer = FakeFileSharer();
    await pumpApp(
      tester,
      households,
      pendingChanges: pending,
      fileSharer: sharer,
    );
    await end(tester, households, testHouseholdId);

    final export = find.byKey(const ValueKey('household-exit-export'));
    expect(
      find.descendant(of: export, matching: find.text(vi.exportToFile)),
      findsOneWidget,
    );
    expect(find.text(vi.householdExitDiscard(2)), findsOneWidget);
    await tester.tap(export);
    await tester.pumpAndSettle();

    final file = sharer.shares.single.single;
    expect(file.name, 'ourmoney-unsynced-2026-11-24.xlsx');
    final sheet = utf8.decode(
      ZipDecoder()
          .decodeBytes(file.bytes)
          .findFile('xl/worksheets/sheet1.xml')!
          .content,
    );
    // The header and three rows.
    expect('<row '.allMatches(sheet), hasLength(4));
    expect(sheet, contains('>acc-1<'));
    expect(sheet, contains('>${vi.exportColumnDeleted}<'));
    expect(pending.discards, isEmpty);
    expect(find.text(vi.householdExitDiscard(2)), findsOneWidget);
  });

  testWidgets('"Xuất ra file" that fails says "Không tạo được file"', (
    tester,
  ) async {
    final households = FakeHouseholdRepository.owner();
    await pumpApp(
      tester,
      households,
      pendingChanges: MemoryPendingChangesRepository(
        count: 1,
        householdId: testHouseholdId,
      ),
      fileSharer: FakeFileSharer()..throws = true,
    );
    await end(tester, households, testHouseholdId);

    await tester.tap(find.byKey(const ValueKey('household-exit-export')));
    await tester.pumpAndSettle();

    expect(find.text(vi.exportFailed), findsOneWidget);
  });

  testWidgets('nothing kept: no "Xuất ra file"', (tester) async {
    final households = FakeHouseholdRepository.owner();
    await pumpApp(tester, households);
    await end(tester, households, testHouseholdId);

    expect(find.byKey(const ValueKey('household-exit-export')), findsNothing);
  });

  testWidgets('in a Safari tab, a change waiting for over a day: the notice '
      'shows the warning band, without "Thêm vào màn hình chính" (no '
      'Navigator above the gate)', (tester) async {
    final households = FakeHouseholdRepository.owner();
    await pumpApp(
      tester,
      households,
      pendingChanges: MemoryPendingChangesRepository(
        count: 1,
        oldestPendingAt: testNow.subtract(const Duration(hours: 25)),
      ),
      homeScreenHint: FakeHomeScreenHintService(wasShown: true),
    );
    await end(tester, households, testHouseholdId);

    expect(find.text(vi.householdExitTitle(testHouseholdName)), findsOneWidget);
    expect(
      find.text('${vi.staleSyncWarning(1)} ${vi.staleSyncWarningInTab}'),
      findsOneWidget,
    );
    expect(find.text(vi.staleSyncAddToHomeScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notice compact light golden (vi)', (tester) async {
    final households = FakeHouseholdRepository.owner();
    await pumpApp(tester, households);
    await end(tester, households, testHouseholdId);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/household_exit_notice_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('changes of that household that could not sync: the notice '
      'says how many are dropped (Story 3.12)', (tester) async {
    final households = FakeHouseholdRepository.owner();
    await pumpApp(
      tester,
      households,
      syncIssues: MemorySyncIssuesRepository(
        issues: SyncIssues(
          rejected: [
            refusedChange('w1', announced: true),
            refusedChange('w2', announced: true),
            refusedChange('w3', householdId: 'other', announced: true),
            // Its version is in the edit history: dropping loses nothing.
            refusedChange(
              'w4',
              reason: RejectReason.olderEdit,
              rejectedVersionWritten: true,
              announced: true,
            ),
          ],
        ),
      ),
    );
    await end(tester, households, testHouseholdId);

    expect(find.text(vi.householdExitRejectedBody(2)), findsOneWidget);
    expect(
      vi.householdExitRejectedBody(2),
      '2 thay đổi không đồng bộ được sẽ bị bỏ.',
    );
    // The flow does not change: "Đã hiểu" as before.
    expect(find.text(vi.householdExitConfirm), findsOneWidget);
    // Refused changes alone are enough to offer "Xuất ra file" (Story 5.1).
    expect(find.byKey(const ValueKey('household-exit-export')), findsOneWidget);
  });

  group('a household deleted by its owner (Story 5.3)', () {
    /// Puts the tombstone of `deleteHousehold` on the user's membership of
    /// [householdId].
    Future<void> delete(
      WidgetTester tester,
      FakeHouseholdRepository households,
      String householdId,
    ) async {
      households
        ..deleted.add(householdId)
        ..emit(households.households!);
      await tester.pumpAndSettle();
    }

    for (final (locale, name) in [
      (fallbackLocale, 'vi'),
      (const Locale('en'), 'en'),
    ]) {
      testWidgets('"Hộ Nhà Minh đã bị xoá" with why, and "Đã hiểu" ($name)', (
        tester,
      ) async {
        final l10n = name == 'en' ? en : vi;
        final households = FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        );
        final localData = FakeLocalDataRepository();
        await pumpApp(tester, households, localData: localData, locale: locale);

        await delete(tester, households, testHouseholdId);

        expect(
          find.text(l10n.householdDeletedTitle(testHouseholdName)),
          findsOneWidget,
        );
        expect(find.text(l10n.householdDeletedBody), findsOneWidget);
        expect(find.text(l10n.householdExitBody), findsNothing);
        expect(find.text(l10n.householdExitConfirm), findsOneWidget);
        expect(
          find.byKey(const ValueKey('household-exit-export')),
          findsNothing,
        );
        expect(find.byType(AppShell), findsNothing);
        expect(localData.clears, 0);

        await tester.tap(find.text(l10n.householdExitConfirm));
        await tester.pumpAndSettle();
        expect(localData.clears, 1);
      });
    }

    testWidgets('the Vietnamese and English texts', (tester) async {
      expect(vi.householdDeletedTitle('Nhà Minh'), 'Hộ Nhà Minh đã bị xoá');
      expect(vi.householdDeletedTitleUnnamed, 'Hộ này đã bị xoá');
      expect(
        vi.householdDeletedBody,
        'Chủ hộ đã xoá Hộ cùng mọi dữ liệu trên máy chủ. Dữ liệu của Hộ trên '
        'máy này sẽ được dọn.',
      );
      expect(en.householdDeletedTitle('Nhà Minh'), 'Nhà Minh was deleted');
    });

    testWidgets('a household never shown here, gone from the list: "Hộ này đã '
        'bị xoá"', (tester) async {
      final households = FakeHouseholdRepository.owner()
        ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Nhà mới')]);
      await pumpApp(tester, households);

      households.emit([testHousehold(id: _newerId, name: 'Nhà mới')]);
      await tester.pumpAndSettle();

      expect(find.text(vi.householdDeletedTitleUnnamed), findsOneWidget);
      expect(find.textContaining(testHouseholdName), findsNothing);
    });

    testWidgets('changes of that household waiting: how many, "Xuất ra file" '
        'and "Bỏ 2 thay đổi"; never dropped on their own', (tester) async {
      final households = FakeHouseholdRepository.owner(
        testHousehold(role: HouseholdRole.editor),
      );
      final pending = MemoryPendingChangesRepository(
        count: 2,
        householdId: testHouseholdId,
      );
      final sharer = FakeFileSharer();
      await pumpApp(
        tester,
        households,
        pendingChanges: pending,
        fileSharer: sharer,
      );

      await delete(tester, households, testHouseholdId);

      expect(
        find.text(vi.householdDeletedTitle(testHouseholdName)),
        findsOneWidget,
      );
      expect(find.text(vi.householdExitPendingBody(2)), findsOneWidget);
      expect(find.text(vi.householdExitDiscard(2)), findsOneWidget);
      final export = find.byKey(const ValueKey('household-exit-export'));
      expect(
        find.descendant(of: export, matching: find.text(vi.exportToFile)),
        findsOneWidget,
      );
      await tester.tap(export);
      await tester.pumpAndSettle();
      expect(sharer.shares, hasLength(1));
      expect(pending.discards, isEmpty);

      await tester.tap(find.text(vi.householdExitDiscard(2)));
      await tester.pump();
      await tester.pump();
      expect(pending.discards, [testHouseholdId]);
    });
  });
}
