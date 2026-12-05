import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/create_household_screen.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/household/household_switcher_sheet.dart';
import 'package:our_money/presentation/household/join_household_screen.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/fab_record.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

import '../../support/fake_household_repository.dart';
import '../../support/fake_user_settings_repository.dart';
import '../../support/shell_harness.dart';

/// Operating systems with their own goldens, as for the other goldens: run
/// `flutter test --update-goldens` on both (Linux in a container on
/// Windows) after an intended UI change.
const Set<String> goldenPlatforms = {'linux', 'windows'};

/// "Nhà Minh" ([testHouseholdName]), where the user is the owner: the newest
/// household, so the app opens it.
const String _minhId = '019b0000-0000-7000-8000-000000000001';

/// "Nhà Lan", where the user is a viewer: older than "Nhà Minh".
const String _lanId = testInviteHouseholdId;

final CurrentHousehold _minh = testHousehold(id: _minhId);
final CurrentHousehold _lan = testHousehold(
  id: _lanId,
  name: 'Nhà Lan',
  role: HouseholdRole.viewer,
);

final Finder _sheet = find.byType(HouseholdSwitcherSheet);
final Finder _topBar = find.byType(AppTopBar);
final Finder _sidebar = find.byType(AppSidebarNav);

Finder _inSheet(Finder matching) =>
    find.descendant(of: _sheet, matching: matching);

/// The household switcher of the top bar (compact) or of the sidebar.
Finder _switcher({bool expanded = false}) => find.descendant(
  of: expanded ? _sidebar : _topBar,
  matching: find.byType(HouseholdSwitcher),
);

/// Pumps the shell in "Nhà Minh" and "Nhà Lan" (or [households]) and opens
/// S9 from the switcher.
Future<
  ({
    FakeHouseholdRepository households,
    FakeUserSettingsRepository settings,
    GoRouter router,
  })
>
_openSheet(
  WidgetTester tester, {
  FakeHouseholdRepository? households,
  FakeUserSettingsRepository? settings,
  Size size = compactSize,
  Locale locale = const Locale('vi'),
  double textScale = 1,
  String location = '/home',
  bool settle = true,
}) async {
  final repository =
      households ?? (FakeHouseholdRepository.loading()..emit([_minh, _lan]));
  final userSettings = settings ?? FakeUserSettingsRepository();
  final router = await pumpShell(
    tester,
    households: repository,
    settings: userSettings,
    size: size,
    locale: locale,
    textScale: textScale,
    location: location,
  );
  await tester.tap(_switcher(expanded: size.width >= expandedSize.width));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }
  return (households: repository, settings: userSettings, router: router);
}

/// The row of household [name] in S9.
Finder _row(String name) => find.ancestor(
  of: _inSheet(find.text(name)),
  matching: find.byType(InkWell),
);

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('the switcher', () {
    testWidgets('has a chevron and is a button "Hộ: {name}" with the hint '
        '"Đổi Hộ"', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester, households: FakeHouseholdRepository.owner(_minh));

      expect(
        find.descendant(
          of: _switcher(),
          matching: find.byIcon(Symbols.expand_more_rounded),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(_switcher()),
        isSemantics(
          label: vi.householdSwitcherLabel('Nhà Minh'),
          hint: vi.householdSwitcherHint,
          isButton: true,
          hasTapAction: true,
        ),
      );
      expect(vi.householdSwitcherHint, 'Đổi Hộ');
      expect(
        find.descendant(of: _switcher(), matching: find.byType(FocusRing)),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('its semantic tap opens S9', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester, households: FakeHouseholdRepository.owner(_minh));

      tester.semantics.tap(
        find.semantics.byLabel(vi.householdSwitcherLabel('Nhà Minh')),
      );
      await tester.pumpAndSettle();

      expect(_sheet, findsOneWidget);
      semantics.dispose();
    });
  });

  group('S9', () {
    testWidgets('compact: from the top bar, lists the households by name '
        'with the role, the current one checked, then the two ways', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _openSheet(tester);

      expect(_sheet, findsOneWidget);
      expect(_inSheet(find.text(vi.householdSwitcherTitle)), findsOneWidget);
      expect(vi.householdSwitcherTitle, 'Chọn Hộ');
      expect(_inSheet(find.text(vi.commonClose)), findsOneWidget);

      // Sorted by name: "Nhà Lan" above "Nhà Minh".
      final lan = tester.getTopLeft(_inSheet(find.text('Nhà Lan'))).dy;
      final minh = tester.getTopLeft(_inSheet(find.text('Nhà Minh'))).dy;
      expect(lan, lessThan(minh));
      expect(_inSheet(find.text(vi.roleViewer)), findsOneWidget);
      expect(_inSheet(find.text(vi.roleOwner)), findsOneWidget);

      // Only the current household has the check, and is selected.
      expect(_inSheet(find.byIcon(Symbols.check_rounded)), findsOneWidget);
      expect(
        find.descendant(
          of: _row('Nhà Minh'),
          matching: find.byIcon(Symbols.check_rounded),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(_row('Nhà Minh')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(_row('Nhà Lan')),
        isSemantics(isButton: true, isSelected: false, hasTapAction: true),
      );

      // After the list, the two ways.
      final create = _inSheet(find.text(vi.householdSwitcherCreate));
      final join = _inSheet(find.text(vi.householdSwitcherJoin));
      expect(create, findsOneWidget);
      expect(join, findsOneWidget);
      expect(tester.getTopLeft(create).dy, greaterThan(minh));
      expect(
        tester.getTopLeft(join).dy,
        greaterThan(tester.getTopLeft(create).dy),
      );
      expect(vi.householdSwitcherCreate, 'Tạo Hộ mới');
      expect(vi.householdSwitcherJoin, 'Tham gia bằng mã');

      // Every row is at least 48 tall.
      for (final row in [
        _row('Nhà Lan'),
        _row('Nhà Minh'),
        _row(vi.householdSwitcherCreate),
        _row(vi.householdSwitcherJoin),
      ]) {
        expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      }
      semantics.dispose();
    });

    testWidgets('expanded: opens from the switcher at the head of the '
        'sidebar', (tester) async {
      await _openSheet(tester, size: expandedSize);

      expect(_sheet, findsOneWidget);
      expect(_inSheet(find.text('Nhà Lan')), findsOneWidget);
      expect(_inSheet(find.text('Nhà Minh')), findsOneWidget);
    });

    testWidgets('"Đóng" closes it', (tester) async {
      final (:router, households: _, settings: _) = await _openSheet(tester);

      await tester.tap(_inSheet(find.text(vi.commonClose)));
      await tester.pumpAndSettle();

      expect(_sheet, findsNothing);
      expect(currentPath(router), '/home');
    });

    testWidgets('one household: one checked row and the two ways', (
      tester,
    ) async {
      await _openSheet(
        tester,
        households: FakeHouseholdRepository.owner(_minh),
      );

      expect(_inSheet(find.byIcon(Symbols.house_rounded)), findsOneWidget);
      expect(_inSheet(find.byIcon(Symbols.check_rounded)), findsOneWidget);
      expect(_inSheet(find.text(vi.householdSwitcherCreate)), findsOneWidget);
      expect(_inSheet(find.text(vi.householdSwitcherJoin)), findsOneWidget);
    });

    testWidgets('a household that ended or cannot be shown is left out', (
      tester,
    ) async {
      final households = FakeHouseholdRepository.loading()
        ..statuses[_lanId] = MemberStatus.left
        ..emit([_minh, _lan, testHousehold(name: 'Nhà cũ')])
        ..householdAnswers[testHouseholdId] = (() => Stream.value(null));
      await _openSheet(tester, households: households);

      expect(_inSheet(find.text('Nhà Minh')), findsOneWidget);
      expect(_inSheet(find.text('Nhà Lan')), findsNothing);
      expect(_inSheet(find.text('Nhà cũ')), findsNothing);
    });

    testWidgets('while a household loads, a progress ring stands in for the '
        'list', (tester) async {
      final answer = StreamController<CurrentHousehold?>.broadcast();
      addTearDown(answer.close);
      final households = FakeHouseholdRepository.loading()
        ..emit([_minh, _lan])
        ..householdAnswers[_lanId] = (() => answer.stream);
      await _openSheet(tester, households: households, settle: false);

      expect(_inSheet(find.byKey(householdSwitcherLoadingKey)), findsOneWidget);
      expect(_inSheet(find.text('Nhà Minh')), findsNothing);
      expect(_inSheet(find.text(vi.householdSwitcherCreate)), findsOneWidget);

      answer.add(_lan);
      await tester.pumpAndSettle();

      expect(_inSheet(find.byKey(householdSwitcherLoadingKey)), findsNothing);
      expect(_inSheet(find.text('Nhà Minh')), findsOneWidget);
      expect(_inSheet(find.text('Nhà Lan')), findsOneWidget);
    });
  });

  group('choosing', () {
    testWidgets('another household: Home of that household, its role, no '
        '[+] for a viewer, a four-item bar, and it is saved as the one used '
        'last', (tester) async {
      final (:router, :settings, households: _) = await _openSheet(
        tester,
        location: '/reports',
      );
      expect(find.byType(FabRecord), findsOneWidget);

      await tester.tap(_row('Nhà Lan'));
      await tester.pumpAndSettle();

      expect(_sheet, findsNothing);
      expect(currentPath(router), '/home');
      expect(
        find.descendant(of: _switcher(), matching: find.text('Nhà Lan')),
        findsOneWidget,
      );
      expect(find.text('Nhà Minh'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(RoleChip),
          matching: find.text(vi.roleViewer),
        ),
        findsOneWidget,
      );
      expect(find.byType(FabRecord), findsNothing);
      expect(
        find.descendant(
          of: find.byType(AppBottomNav),
          matching: find.byType(FocusRing),
        ),
        findsNWidgets(4),
      );
      expect(settings.calls, [
        (
          method: FakeSettingsMethod.lastHousehold,
          uid: 'test-uid',
          value: _lanId,
        ),
      ]);

      // S9 now checks "Nhà Lan" only.
      await tester.tap(_switcher());
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: _row('Nhà Lan'),
          matching: find.byIcon(Symbols.check_rounded),
        ),
        findsOneWidget,
      );
      expect(_inSheet(find.byIcon(Symbols.check_rounded)), findsOneWidget);
    });

    testWidgets('a refused save keeps the household chosen', (tester) async {
      final settings = FakeUserSettingsRepository()
        ..resultFor = ((_) => const Err(SyncRejectedFailure()));
      await _openSheet(tester, settings: settings);

      await tester.tap(_row('Nhà Lan'));
      await tester.pumpAndSettle();

      expect(settings.calls, hasLength(1));
      expect(
        find.descendant(of: _switcher(), matching: find.text('Nhà Lan')),
        findsOneWidget,
      );
    });

    testWidgets('the current household only closes the sheet', (tester) async {
      final (:router, :settings, households: _) = await _openSheet(
        tester,
        location: '/reports',
      );

      await tester.tap(_row('Nhà Minh'));
      await tester.pumpAndSettle();

      expect(_sheet, findsNothing);
      expect(currentPath(router), '/reports');
      expect(settings.calls, isEmpty);
    });

    testWidgets('expanded: another household changes the sidebar', (
      tester,
    ) async {
      await _openSheet(tester, size: expandedSize);

      await tester.tap(_row('Nhà Lan'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: _switcher(expanded: true),
          matching: find.text('Nhà Lan'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('"Tạo Hộ mới" opens S3 with "Huỷ"', (tester) async {
      final (:router, households: _, settings: _) = await _openSheet(tester);

      await tester.tap(_inSheet(find.text(vi.householdSwitcherCreate)));
      await tester.pumpAndSettle();

      expect(_sheet, findsNothing);
      expect(currentPath(router), AppRoutes.createHousehold);
      expect(find.byType(CreateHouseholdScreen), findsOneWidget);
      expect(find.text(vi.commonCancel), findsOneWidget);

      await tester.tap(find.text(vi.commonCancel));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/home');
      expect(
        find.descendant(of: _switcher(), matching: find.text('Nhà Minh')),
        findsOneWidget,
      );
    });

    testWidgets('"Tạo Hộ mới", then creating: Home of the new household as '
        'its owner, and S9 lists every household', (tester) async {
      final (:router, :households, settings: _) = await _openSheet(
        tester,
        households: FakeHouseholdRepository.loading()..emit([_lan]),
      );

      await tester.tap(_inSheet(find.text(vi.householdSwitcherCreate)));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Nhà 2');
      await tester.tap(find.text(vi.createHouseholdSubmit).last);
      await tester.pumpAndSettle();

      expect(currentPath(router), '/home');
      expect(
        find.descendant(of: _switcher(), matching: find.text('Nhà 2')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(RoleChip),
          matching: find.text(vi.roleOwner),
        ),
        findsOneWidget,
      );
      expect(households.households, hasLength(2));

      await tester.tap(_switcher());
      await tester.pumpAndSettle();
      expect(_inSheet(find.text('Nhà 2')), findsOneWidget);
      expect(_inSheet(find.text('Nhà Lan')), findsOneWidget);
      expect(
        find.descendant(
          of: _row('Nhà 2'),
          matching: find.byIcon(Symbols.check_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets('"Tham gia bằng mã" opens S4 with an empty code and "Huỷ"', (
      tester,
    ) async {
      final (:router, households: _, settings: _) = await _openSheet(tester);

      await tester.tap(_inSheet(find.text(vi.householdSwitcherJoin)));
      await tester.pumpAndSettle();

      expect(_sheet, findsNothing);
      expect(currentPath(router), AppRoutes.join);
      expect(find.byType(JoinHouseholdScreen), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byKey(joinCodeFieldKey))
            .controller!
            .text,
        isEmpty,
      );
      expect(find.text(vi.commonCancel), findsOneWidget);
    });
  });

  group('opening the app again', () {
    testWidgets('opens Home of the household used last when it is still '
        'active, not the newest one', (tester) async {
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.loading()..emit([_minh, _lan]),
        settings: FakeUserSettingsRepository(
          const UserSettings(lastHouseholdId: _lanId),
        ),
      );

      expect(
        find.descendant(of: _switcher(), matching: find.text('Nhà Lan')),
        findsOneWidget,
      );
      expect(find.text('Nhà Minh'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(RoleChip),
          matching: find.text(vi.roleViewer),
        ),
        findsOneWidget,
      );
    });
  });

  group('in English', () {
    testWidgets('the sheet and the hint are English', (tester) async {
      final semantics = tester.ensureSemantics();
      await _openSheet(tester, locale: const Locale('en'));

      expect(_inSheet(find.text(en.householdSwitcherTitle)), findsOneWidget);
      expect(_inSheet(find.text(en.householdSwitcherCreate)), findsOneWidget);
      expect(_inSheet(find.text(en.householdSwitcherJoin)), findsOneWidget);
      expect(_inSheet(find.text(en.roleViewer)), findsOneWidget);
      expect(_inSheet(find.text(en.commonClose)), findsOneWidget);
      expect(
        tester.getSemantics(_switcher()),
        isSemantics(
          label: en.householdSwitcherLabel('Nhà Minh'),
          hint: en.householdSwitcherHint,
          isButton: true,
        ),
      );
      semantics.dispose();
    });
  });

  for (final locale in const [Locale('vi'), Locale('en')]) {
    testWidgets('200% text at 360 in ${locale.languageCode}: nothing '
        'overflows', (tester) async {
      await _openSheet(tester, locale: locale, textScale: 2);

      expect(tester.takeException(), isNull);
      expect(_sheet, findsOneWidget);
    });
  }

  testWidgets('S9 meets the tap target guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await _openSheet(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('household_switcher_sheet_compact golden', (tester) async {
    await _openSheet(tester);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/'
        'household_switcher_sheet_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
