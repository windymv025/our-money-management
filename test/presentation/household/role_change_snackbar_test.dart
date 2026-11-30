import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/household/role_change_snackbar.dart';
import 'package:our_money/presentation/shell/fab_record.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';

const String _otherId = '019a0000-0000-7000-8000-000000000002';

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Finder chip(String role) =>
      find.descendant(of: find.byType(RoleChip), matching: find.text(role));

  Finder snackBarText(String text) =>
      find.descendant(of: find.byType(SnackBar), matching: find.text(text));

  /// The whole app (`OurMoneyApp`, where the listener sits in the
  /// builder), signed in, on Home of [households].
  Future<void> pumpApp(
    WidgetTester tester,
    FakeHouseholdRepository households, {
    Locale locale = fallbackLocale,
  }) => pumpAuthApp(
    tester,
    auth: FakeAuthService.signedIn(),
    households: households,
    locale: locale,
  );

  testWidgets('the first load says nothing', (tester) async {
    await pumpApp(
      tester,
      FakeHouseholdRepository.owner(testHousehold(role: HouseholdRole.editor)),
    );
    expect(chip(vi.roleEditor), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('editor to viewer while open: "Vai trò của bạn giờ là Người '
      'xem", [+] goes and the chip follows', (tester) async {
    final households = FakeHouseholdRepository.owner(
      testHousehold(role: HouseholdRole.editor),
    );
    await pumpApp(tester, households);
    expect(find.byType(FabRecord), findsOneWidget);

    households.emit([testHousehold(role: HouseholdRole.viewer)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(snackBarText(vi.yourRoleChanged(vi.roleViewer)), findsOneWidget);
    expect(chip(vi.roleViewer), findsOneWidget);
    expect(find.byType(FabRecord), findsNothing);
  });

  testWidgets('every reason counts: handing over and receiving ownership', (
    tester,
  ) async {
    final households = FakeHouseholdRepository.owner();
    await pumpApp(tester, households);

    households.emit([testHousehold(role: HouseholdRole.editor)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(snackBarText(vi.yourRoleChanged(vi.roleEditor)), findsOneWidget);

    // A new one replaces the one showing.
    households.emit([testHousehold()]);
    await tester.pumpAndSettle();
    expect(snackBarText(vi.yourRoleChanged(vi.roleOwner)), findsOneWidget);
    expect(snackBarText(vi.yourRoleChanged(vi.roleEditor)), findsNothing);
  });

  testWidgets('a new role right after a reload of the same household: the '
      'snackbar', (tester) async {
    // The first read answers the owner; after the reload, the role comes
    // from [later] while the owner is kept (loading with a value).
    final later = StreamController<CurrentHousehold?>();
    addTearDown(later.close);
    var reads = 0;
    final households = FakeHouseholdRepository.owner()
      ..householdAnswer = () =>
          reads++ == 0 ? Stream.value(testHousehold()) : later.stream;
    await pumpApp(tester, households);
    expect(chip(vi.roleOwner), findsOneWidget);

    ProviderScope.containerOf(tester.element(find.byType(RoleChangeSnackbar)))
        .invalidate(currentHouseholdProvider);
    await tester.pump();
    later.add(testHousehold(role: HouseholdRole.editor));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(snackBarText(vi.yourRoleChanged(vi.roleEditor)), findsOneWidget);
  });

  testWidgets('switching households (S9) says nothing, even to another role', (
    tester,
  ) async {
    final households = FakeHouseholdRepository.owner()
      ..emit([
        testHousehold(),
        testHousehold(
          id: _otherId,
          name: 'Nhà Lan',
          role: HouseholdRole.viewer,
        ),
      ]);
    await pumpApp(tester, households);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RoleChangeSnackbar)),
    );
    container.read(preferredHouseholdIdProvider.notifier).set(testHouseholdId);
    await tester.pumpAndSettle();
    expect(chip(vi.roleOwner), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    container.read(preferredHouseholdIdProvider.notifier).set(_otherId);
    await tester.pumpAndSettle();

    expect(chip(vi.roleViewer), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('only write_locked changes: nothing', (tester) async {
    final households = FakeHouseholdRepository.owner(
      testHousehold(role: HouseholdRole.editor),
    );
    await pumpApp(tester, households);

    households.emit([
      testHousehold(role: HouseholdRole.editor, writeLocked: true),
    ]);
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('in English', (tester) async {
    final households = FakeHouseholdRepository.owner(
      testHousehold(role: HouseholdRole.editor),
    );
    await pumpApp(tester, households, locale: const Locale('en'));

    households.emit([testHousehold(role: HouseholdRole.viewer)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(snackBarText(en.yourRoleChanged(en.roleViewer)), findsOneWidget);
  });
}
