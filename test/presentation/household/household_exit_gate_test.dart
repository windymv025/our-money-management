import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/create_household_screen.dart';
import 'package:our_money/presentation/household/household_exit_gate.dart';
import 'package:our_money/presentation/shell/app_shell.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_local_data_repository.dart';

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
    Locale locale = fallbackLocale,
    double textScale = 1,
  }) async {
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      households: households,
      localData: localData,
      pendingChanges: pendingChanges,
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
}
