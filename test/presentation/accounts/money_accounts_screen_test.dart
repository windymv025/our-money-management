import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_collapsed_groups_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart';
import 'package:our_money/presentation/accounts/account_detail_screen.dart';
import 'package:our_money/presentation/accounts/account_form_screen.dart';
import 'package:our_money/presentation/accounts/account_group_header.dart';
import 'package:our_money/presentation/accounts/deleted_accounts_screen.dart';
import 'package:our_money/presentation/accounts/money_accounts_screen.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/hero_card.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/accounts';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

String _money(int minor, [String currency = 'VND']) =>
    formatMoney(Money(minor, currency), AppLanguage.vi);

Finder _card(String id) => find.byKey(ValueKey('account-card-$id'));

Finder _header(String key) => find.byKey(ValueKey('account-group-header-$key'));

/// Opens the ⋮ menu of the top bar and taps the item [text].
Future<void> _menuItem(WidgetTester tester, String text) async {
  await tester.tap(find.byKey(const ValueKey('money-accounts-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// Seeds the household of most tests: "Ngân hàng" (Techcombank 1.000.000,
/// Vietcombank 500.000), "Tiền mặt" (Ví 200.000), an empty group "Trống",
/// a hidden MoMo (300.000) and a debit card on Techcombank in "Thẻ ghi nợ".
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedGroup(
    server,
    accountGroup('bank', name: 'Ngân hàng', defaultForType: AccountType.bank),
  );
  seedGroup(
    server,
    accountGroup(
      'cash',
      name: 'Tiền mặt',
      sortOrder: 1,
      defaultForType: AccountType.cash,
    ),
  );
  seedGroup(
    server,
    accountGroup(
      'card',
      name: 'Thẻ ghi nợ',
      sortOrder: 2,
      defaultForType: AccountType.debitCard,
    ),
  );
  seedGroup(server, accountGroup('empty', name: 'Trống', sortOrder: 3));
  seedAccount(
    server,
    account(
      'T',
      name: 'Techcombank',
      groupId: 'bank',
      initialBalance: vnd(1000000),
    ),
  );
  seedAccount(
    server,
    account(
      'V',
      name: 'Vietcombank',
      groupId: 'bank',
      sortOrder: 1,
      initialBalance: vnd(500000),
    ),
  );
  seedAccount(
    server,
    account(
      'W',
      name: 'Ví',
      type: AccountType.cash,
      groupId: 'cash',
      initialBalance: vnd(200000),
    ),
  );
  seedAccount(
    server,
    account(
      'M',
      name: 'MoMo',
      type: AccountType.eWallet,
      groupId: 'cash',
      sortOrder: 1,
      hidden: true,
      initialBalance: vnd(300000),
    ),
  );
  seedAccount(
    server,
    account(
      'D',
      name: 'Thẻ TCB',
      type: AccountType.debitCard,
      groupId: 'card',
      linkedAccountId: 'T',
    ),
  );
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
  MemoryCollapsedGroupsRepository? collapsed,
  Brightness brightness = Brightness.light,
}) => pumpShell(
  tester,
  location: _path,
  brightness: brightness,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
  collapsedGroups: collapsed,
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('shows the total, each group with its total and its cards, '
      'and the hidden section collapsed at the end', (tester) async {
    await _pump(tester, _seeded());

    expect(find.byType(MoneyAccountsBody), findsOneWidget);
    expect(find.text(vi.moneyAccountsTotal), findsOneWidget);
    // Total: 1.000.000 + 500.000 + 200.000 + 300.000 (hidden counts); the
    // net worth chart is a one-line row, so the figure is a text of its own
    // only here.
    expect(find.text(_money(2000000)), findsOneWidget);
    expect(find.text('Ngân hàng'), findsOneWidget);
    expect(find.text(_money(1500000)), findsOneWidget);
    expect(_card('T'), findsOneWidget);
    expect(_card('V'), findsOneWidget);
    expect(_card('W'), findsOneWidget);
    expect(
      tester.getTopLeft(_card('T')).dy,
      lessThan(tester.getTopLeft(_card('V')).dy),
    );
    // The debit card: its line names the linked account, no amount.
    expect(
      find.descendant(
        of: _card('D'),
        matching: find.text(vi.accountDebitCardLine('Techcombank')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('D'), matching: find.textContaining('₫')),
      findsNothing,
    );
    // The owner sees the empty group.
    expect(find.text('Trống'), findsOneWidget);
    expect(find.text(vi.accountSectionEmpty), findsOneWidget);
    // Hidden: its own section, collapsed by default.
    expect(find.text(vi.accountSectionHidden(1)), findsOneWidget);
    expect(_card('M'), findsNothing);
    await tester.scrollUntilVisible(
      _header(hiddenSectionKey),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getTopLeft(_header(hiddenSectionKey)).dy,
      greaterThan(tester.getTopLeft(_header('empty')).dy),
    );
  });

  testWidgets('a group header collapses and opens its section, says so to '
      'screen readers, and keeps it on this device', (tester) async {
    final semantics = tester.ensureSemantics();
    final collapsed = MemoryCollapsedGroupsRepository();
    await _pump(tester, _seeded(), collapsed: collapsed);

    final node = tester.getSemantics(find.text('Ngân hàng'));
    expect(node.flagsCollection.isHeader, isTrue);
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.value, vi.accountSectionExpanded);

    await tester.tap(find.text('Ngân hàng'));
    await tester.pumpAndSettle();
    expect(_card('T'), findsNothing);
    expect(_card('W'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Ngân hàng')).value,
      vi.accountSectionCollapsed,
    );
    expect(collapsed.stored['test-uid/$testHouseholdId'], {'bank'});

    // The hidden section opens on a tap.
    await tester.scrollUntilVisible(
      _header(hiddenSectionKey),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(vi.accountSectionHidden(1)));
    await tester.pumpAndSettle();
    expect(_card('M'), findsOneWidget);
    expect(collapsed.stored['test-uid/$testHouseholdId'], {
      'bank',
      hiddenSectionKey,
    });
    semantics.dispose();
  });

  testWidgets('a collapsed state kept earlier shows at once', (tester) async {
    final collapsed = MemoryCollapsedGroupsRepository()
      ..stored['test-uid/$testHouseholdId'] = {'cash', hiddenSectionKey};
    await _pump(tester, _seeded(), collapsed: collapsed);
    expect(_card('W'), findsNothing);
    expect(_card('T'), findsOneWidget);
    await tester.scrollUntilVisible(
      _card('M'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_card('M'), findsOneWidget);
  });

  testWidgets('a negative group total has − and the expense colour; an '
      'account out of the total has its tag', (tester) async {
    final server = MemoryLedgerServer();
    seedGroup(server, accountGroup('G', name: 'Nợ'));
    seedAccount(
      server,
      account('A', name: 'Vay', groupId: 'G', initialBalance: vnd(-500000)),
    );
    seedAccount(
      server,
      account('B', name: 'Ví', groupId: 'G', initialBalance: vnd(200000)),
    );
    seedAccount(
      server,
      account(
        'S',
        name: 'Tiết kiệm',
        groupId: 'G',
        initialBalance: vnd(50000000),
      ).copyWith(includeInTotal: false),
    );
    await _pump(tester, server);

    final negative = _money(-300000);
    expect(negative, startsWith(minusSign));
    final inChart = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('net-worth-chart')),
            matching: find.text(negative),
          ),
        )
        .toSet();
    final totals = tester
        .widgetList<Text>(find.text(negative))
        .where((text) => !inChart.contains(text))
        .toList();
    // The total line and the group header.
    expect(totals, hasLength(2));
    final colors = tester.element(find.byType(MoneyAccountsBody)).appColors;
    for (final text in totals) {
      expect(text.style?.color, colors.expenseText);
    }
    expect(
      find.descendant(
        of: _card('S'),
        matching: find.text(vi.accountTagNotInTotal),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: _card('A'),
              matching: find.text(_money(-500000)),
            ),
          )
          .style
          ?.color,
      colors.expenseText,
    );
  });

  testWidgets('screen readers hear negative amounts as "âm … đồng", never ₫', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final server = MemoryLedgerServer();
    seedGroup(server, accountGroup('G', name: 'Nợ'));
    seedAccount(
      server,
      account('A', name: 'Vay', groupId: 'G', initialBalance: vnd(-500000)),
    );
    seedAccount(
      server,
      account('B', name: 'Ví', groupId: 'G', initialBalance: vnd(200000)),
    );
    await _pump(tester, server);

    // The card of "Vay".
    expect(
      find.semantics.byLabel(RegExp('Vay.*âm 500.000 đồng', dotAll: true)),
      findsOneWidget,
    );
    // The total line, the group header and the chart's summary row.
    expect(find.semantics.byLabel(RegExp('âm 300.000 đồng')), findsNWidgets(3));
    expect(find.semantics.byLabel(RegExp('₫')), findsNothing);
    handle.dispose();
  });

  testWidgets('"Xếp tài khoản chưa có nhóm theo loại" groups them, then '
      'goes away', (tester) async {
    final server = _seeded();
    seedAccount(server, account('S', name: 'Sổ', type: AccountType.savings));
    await _pump(tester, server);
    final button = find.byKey(const ValueKey('money-accounts-group-by-type'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(button, findsNothing);
    expect(find.text(vi.accountSectionUngrouped), findsNothing);
    final id = server.document(
      'households/$testHouseholdId/accounts/S',
    )!['group_id'];
    expect(
      server.document(
        'households/$testHouseholdId/account_groups/$id',
      )!['name'],
      vi.accountGroupDefaultSavings,
    );
  });

  testWidgets('an account whose group is gone shows under "Chưa xếp nhóm"', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    seedGroup(server, accountGroup('G', name: 'Ngân hàng'));
    seedAccount(server, account('A', name: 'Mồ côi', groupId: 'gone'));
    seedAccount(server, account('B', name: 'Trong nhóm', groupId: 'G'));
    await _pump(tester, server);
    expect(find.text(vi.accountSectionUngrouped), findsOneWidget);
    expect(
      tester.getTopLeft(_header(ungroupedSectionKey)).dy,
      greaterThan(tester.getTopLeft(_card('B')).dy),
    );
  });

  group('the owner', () {
    testWidgets('has the buttons; a card opens S26, which opens S25 to '
        'edit it', (tester) async {
      final router = await _pump(tester, _seeded());
      // "+" and ⋮ are on the top bar; no big buttons in the content.
      expect(
        find.byKey(const ValueKey('money-accounts-create')),
        findsOneWidget,
      );
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(TonalButton), findsNothing);
      expect(find.byTooltip(vi.homeCreateMoneyAccount), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('money-accounts-menu')));
      await tester.pumpAndSettle();
      expect(find.text(vi.accountGroupCreate), findsOneWidget);
      expect(find.text(vi.moneyAccountsReorder), findsOneWidget);
      await tester.tapAt(const Offset(5, 400));
      await tester.pumpAndSettle();

      await tester.ensureVisible(_card('T'));
      await tester.pumpAndSettle();
      await tester.tap(_card('T'));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts/T');
      expect(find.byType(AccountDetailScreen), findsOneWidget);
      expect(find.byType(AccountFormScreen), findsNothing);

      await tester.tap(find.byKey(const ValueKey('account-detail-edit')));
      await tester.pumpAndSettle();
      final form = tester.widget<AccountFormScreen>(
        find.byType(AccountFormScreen),
      );
      expect(form.accountId, 'T');
    });

    testWidgets('a hidden card opens S26 too', (tester) async {
      final router = await _pump(tester, _seeded());
      await tester.scrollUntilVisible(
        _header(hiddenSectionKey),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(vi.accountSectionHidden(1)));
      await tester.pumpAndSettle();
      await tester.ensureVisible(_card('M'));
      await tester.tap(_card('M'));
      await tester.pumpAndSettle();
      expect(currentPath(router), startsWith('/accounts/'));
      expect(find.byType(AccountDetailScreen), findsOneWidget);
      expect(find.text(vi.accountTagHidden), findsOneWidget);
    });

    testWidgets('"Tạo Tài khoản tiền" opens S25 outside the shell', (
      tester,
    ) async {
      await _pump(tester, _seeded());
      await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
      await tester.pumpAndSettle();
      expect(find.byType(AccountFormScreen), findsOneWidget);
      expect(
        tester
            .widget<AccountFormScreen>(find.byType(AccountFormScreen))
            .accountId,
        isNull,
      );
    });

    testWidgets('"Bỏ ẩn" brings a hidden account back to its group', (
      tester,
    ) async {
      final server = _seeded();
      await _pump(tester, server);
      await tester.scrollUntilVisible(
        _header(hiddenSectionKey),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(vi.accountSectionHidden(1)));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(vi.accountUnhide),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(vi.accountUnhide));
      await tester.pumpAndSettle();

      expect(
        server.document('households/$testHouseholdId/accounts/M')!['hidden'],
        isFalse,
      );
      expect(find.text(vi.accountSectionHidden(1)), findsNothing);
      expect(
        find.descendant(
          of: find.byType(MoneyAccountsBody),
          matching: _card('M'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('creates, renames and deletes a group', (tester) async {
      final server = _seeded();
      await _pump(tester, server);

      await _menuItem(tester, vi.accountGroupCreate);
      await tester.tap(find.text(vi.commonSave));
      await tester.pumpAndSettle();
      expect(find.text(vi.accountGroupNameEmpty), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('account-group-name')),
        '  Tiết kiệm ',
      );
      await tester.tap(find.text(vi.commonSave));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      final groups = server.paths
          .where((path) => path.contains('/account_groups/'))
          .map(server.document)
          .where((doc) => doc!['name'] == 'Tiết kiệm');
      expect(groups, hasLength(1));
      expect(groups.single!['sort_order'], 4);

      // Rename "Trống" from its menu.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('account-group-menu-empty')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('account-group-menu-empty')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.accountGroupRename));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('account-group-name')),
        'Để dành',
      );
      await tester.tap(find.text(vi.commonSave));
      await tester.pumpAndSettle();
      expect(
        server.document(
          'households/$testHouseholdId/account_groups/empty',
        )!['name'],
        'Để dành',
      );

      // Delete it: it is empty, so its menu has "Xoá nhóm".
      await tester.tap(find.byKey(const ValueKey('account-group-menu-empty')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.accountGroupDelete));
      await tester.pumpAndSettle();
      expect(find.text(vi.accountGroupDeleteTitle('Để dành')), findsOneWidget);
      await tester.tap(find.text(vi.commonDelete));
      await tester.pumpAndSettle();
      expect(
        server.document(
          'households/$testHouseholdId/account_groups/empty',
        )!['deleted_at'],
        isA<DateTime>(),
      );
      expect(find.text('Để dành'), findsNothing);
    });

    testWidgets('a group holding only a hidden account has no "Xoá nhóm"', (
      tester,
    ) async {
      final server = MemoryLedgerServer();
      seedGroup(server, accountGroup('G', name: 'Ví'));
      seedGroup(server, accountGroup('B', name: 'Ngân hàng', sortOrder: 1));
      seedAccount(
        server,
        account('M', name: 'MoMo', groupId: 'G', hidden: true),
      );
      seedAccount(server, account('T', name: 'Techcombank', groupId: 'B'));
      await _pump(tester, server);
      expect(find.text(vi.accountSectionEmpty), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('account-group-menu-G')));
      await tester.pumpAndSettle();
      expect(find.text(vi.accountGroupRename), findsOneWidget);
      expect(find.text(vi.accountGroupDelete), findsNothing);
    });

    testWidgets('a group that only a private account uses has "Xoá nhóm"', (
      tester,
    ) async {
      final server = MemoryLedgerServer();
      seedGroup(server, accountGroup('G', name: 'Ví'));
      seedPrivateAccount(
        server,
        account(
          'M',
          name: 'MoMo',
          groupId: 'G',
          visibility: const AccountVisibility.private(testMembershipId),
        ),
      );
      seedAccount(server, account('T', name: 'Techcombank'));
      await _pump(tester, server);
      await tester.tap(find.byKey(const ValueKey('account-group-menu-G')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.accountGroupDelete));
      await tester.pumpAndSettle();
      expect(find.text(vi.accountGroupDeleteBody), findsOneWidget);
    });

    testWidgets('a group with accounts has no "Xoá nhóm"', (tester) async {
      await _pump(tester, _seeded());
      await tester.tap(find.byKey(const ValueKey('account-group-menu-bank')));
      await tester.pumpAndSettle();
      expect(find.text(vi.accountGroupRename), findsOneWidget);
      expect(find.text(vi.accountGroupDelete), findsNothing);
    });

    testWidgets('dragging an account handle gives the same order as "Lên"', (
      tester,
    ) async {
      final server = _seeded();
      await _pump(tester, server);
      await _menuItem(tester, vi.moneyAccountsReorder);

      // Drag Vietcombank above Techcombank by its handle.
      final handle = find
          .descendant(
            of: find.byKey(const ValueKey('reorder-account-V')),
            matching: find.byIcon(Symbols.drag_handle_rounded),
          )
          .first;
      final above = tester
          .getTopLeft(find.byKey(const ValueKey('reorder-account-T')))
          .dy;
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 50));
      // Past the touch slop first, then up in small steps.
      final distance = tester.getCenter(handle).dy - (above - 10);
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(Offset(0, -distance / 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      Object? sortOf(String path) =>
          server.document('households/$testHouseholdId/$path')!['sort_order'];
      expect(sortOf('accounts/V'), 0);
      expect(sortOf('accounts/T'), 1);
    });

    testWidgets('reorder mode: Lên / Xuống move accounts and groups, writing '
        'only what moved; "Chuyển tới nhóm…" moves an account last', (
      tester,
    ) async {
      final server = _seeded();
      await _pump(tester, server);
      String sortOf(String path) {
        final doc = server.document('households/$testHouseholdId/$path')!;
        return '${doc['sort_order']}';
      }

      final writes = <String>[];
      server.changes.listen(writes.add);

      await _menuItem(tester, vi.moneyAccountsReorder);
      expect(find.text(vi.moneyAccountsReorderDone), findsOneWidget);
      expect(find.byIcon(Symbols.drag_handle_rounded), findsWidgets);
      // The hidden account cannot move.
      expect(find.byKey(const ValueKey('reorder-account-M')), findsNothing);

      Finder inRow(String key, String text) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.widgetWithText(TextButton, text),
      );

      // Vietcombank up: it and Techcombank swap, two documents written.
      await tester.tap(inRow('reorder-account-V', vi.reorderMoveUp).first);
      await tester.pumpAndSettle();
      expect(sortOf('accounts/V'), '0');
      expect(sortOf('accounts/T'), '1');
      expect(writes.toSet(), {
        'households/$testHouseholdId/accounts/V',
        'households/$testHouseholdId/accounts/T',
      });
      // The first row cannot go up.
      final up = tester.widget<TextButton>(
        inRow('reorder-account-V', vi.reorderMoveUp).first,
      );
      expect(up.onPressed, isNull);

      // "Tiền mặt" down: it goes after "Thẻ ghi nợ".
      writes.clear();
      final groupRow = find.byKey(const ValueKey('reorder-group-cash'));
      await tester.tap(
        find
            .descendant(
              of: groupRow,
              matching: find.widgetWithText(TextButton, vi.reorderMoveDown),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(sortOf('account_groups/cash'), '2');
      expect(sortOf('account_groups/card'), '1');
      expect(writes.toSet(), {
        'households/$testHouseholdId/account_groups/cash',
        'households/$testHouseholdId/account_groups/card',
      });

      // Ví to "Ngân hàng": last there.
      await tester.tap(inRow('reorder-account-W', vi.accountMoveToGroup));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(SimpleDialog),
          matching: find.text('Ngân hàng'),
        ),
      );
      await tester.pumpAndSettle();
      final moved = server.document('households/$testHouseholdId/accounts/W')!;
      expect(moved['group_id'], 'bank');
      expect(moved['sort_order'], 2);

      await tester.tap(find.text(vi.moneyAccountsReorderDone));
      await tester.pumpAndSettle();
      expect(find.text(vi.moneyAccountsReorderDone), findsNothing);
      expect(
        tester.getTopLeft(_card('W')).dy,
        greaterThan(tester.getTopLeft(_card('T')).dy),
      );
    });
  });

  for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
    testWidgets('${role.name}: reads only; no button, a card opens S26 '
        'without "Điều chỉnh số dư" or "Sửa", no empty group', (tester) async {
      final router = await _pump(tester, _seeded(), role: role);
      expect(_card('T'), findsOneWidget);
      expect(find.byKey(const ValueKey('money-accounts-create')), findsNothing);
      expect(find.byKey(const ValueKey('money-accounts-menu')), findsNothing);
      expect(find.text(vi.homeCreateMoneyAccount), findsNothing);
      expect(find.text(vi.accountGroupCreate), findsNothing);
      expect(find.text(vi.moneyAccountsReorder), findsNothing);
      expect(find.byType(PopupMenuButton<VoidCallback>), findsNothing);
      expect(find.text('Trống'), findsNothing);
      await tester.tap(_card('T'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountFormScreen), findsNothing);
      expect(currentPath(router), '/accounts/T');
      expect(find.byType(AccountDetailScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('account-detail-adjust')), findsNothing);
      expect(find.byKey(const ValueKey('account-detail-edit')), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), _path);
      await tester.scrollUntilVisible(
        _header(hiddenSectionKey),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(vi.accountSectionHidden(1)));
      await tester.pumpAndSettle();
      expect(find.text(vi.accountUnhide), findsNothing);
    });
  }

  group('the entry to S28 (Story 3.16)', () {
    final entry = find.byKey(const ValueKey('deleted-accounts-entry'));

    MemoryLedgerServer withDeleted() {
      final server = _seeded();
      for (final id in ['X', 'Y']) {
        seedAccount(
          server,
          account(id, name: 'Đã xoá $id', deletedAt: DateTime.utc(2026, 11)),
        );
      }
      return server;
    }

    testWidgets('none while nothing is deleted', (tester) async {
      await _pump(tester, _seeded());
      expect(entry, findsNothing);
    });

    testWidgets('the owner\'s last row, "(N)", at least 48 high, read as a '
        'button; it opens S28', (tester) async {
      final semantics = tester.ensureSemantics();
      final router = await _pump(tester, withDeleted());
      await tester.scrollUntilVisible(
        entry,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      expect(find.text(vi.deletedAccountsEntry(2)), findsOneWidget);
      expect(_card('X'), findsNothing);
      expect(
        tester.getTopLeft(entry).dy,
        greaterThan(tester.getTopLeft(_header(hiddenSectionKey)).dy),
      );
      expect(tester.getSize(entry).height, greaterThanOrEqualTo(48));
      expect(
        tester.getSemantics(entry),
        matchesSemantics(
          label: vi.deletedAccountsEntry(2),
          isButton: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(currentPath(router), '/money-account/deleted');
      expect(find.byType(DeletedAccountsScreen), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('under the empty state too', (tester) async {
      final server = MemoryLedgerServer();
      seedAccount(server, account('Z', deletedAt: DateTime.utc(2026, 11, 2)));
      await _pump(tester, server);
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text(vi.deletedAccountsEntry(1)), findsOneWidget);
      expect(
        tester.getTopLeft(entry).dy,
        greaterThan(tester.getTopLeft(find.byType(EmptyState)).dy),
      );
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.byType(DeletedAccountsScreen), findsOneWidget);
    });

    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      testWidgets('${role.name}: no entry', (tester) async {
        await _pump(tester, withDeleted(), role: role);
        await tester.scrollUntilVisible(
          _header(hiddenSectionKey),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(entry, findsNothing);
      });
    }
  });

  testWidgets('no live account: the empty state, with the button for the '
      'owner only', (tester) async {
    final server = MemoryLedgerServer();
    seedGroup(server, accountGroup('G'));
    seedAccount(server, account('Z', deletedAt: DateTime.utc(2026, 11, 2)));
    await _pump(tester, server);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(vi.emptyMoneyAccountsTitle), findsOneWidget);
    expect(find.text(vi.homeNoMoneyAccountsOwnerBody), findsOneWidget);
    await tester.tap(find.text(vi.homeCreateMoneyAccount));
    await tester.pumpAndSettle();
    expect(find.byType(AccountFormScreen), findsOneWidget);
  });

  testWidgets('the viewer of an empty household reads that the owner has '
      'not made one', (tester) async {
    await _pump(tester, MemoryLedgerServer(), role: HouseholdRole.viewer);
    expect(find.text(vi.homeNoMoneyAccountsOthersBody), findsOneWidget);
    expect(find.text(vi.homeCreateMoneyAccount), findsNothing);
  });

  testWidgets('a progress ring until the ledger has loaded', (tester) async {
    final server = _seeded()..reachable = false;
    await pumpShell(
      tester,
      location: _path,
      households: FakeHouseholdRepository.owner(),
      ledger: MemoryLedgerBackend(server),
      settle: false,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    server.reachable = true;
    await tester.pumpAndSettle();
    expect(_card('T'), findsOneWidget);
  });

  group('one grouped list column on every window class', () {
    for (final size in [
      compactSize,
      const Size(700, 900),
      const Size(1280, 900),
    ]) {
      testWidgets('${size.width}: one account per row, in a 680 column', (
        tester,
      ) async {
        final server = MemoryLedgerServer();
        seedGroup(server, accountGroup('G'));
        for (final id in ['a', 'b', 'c', 'd']) {
          seedAccount(server, account(id, name: id, groupId: 'G'));
        }
        await _pump(tester, server, size: size);
        final lefts = {
          for (final id in ['a', 'b', 'c', 'd'])
            tester.getTopLeft(_card(id)).dx,
        };
        expect(lefts, hasLength(1));
        for (final id in ['a', 'b', 'c', 'd']) {
          expect(tester.getSize(_card(id)).width, lessThanOrEqualTo(680));
        }
      });
    }
  });

  testWidgets('200% text at 360, in both languages: no overflow', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      await _pump(tester, _seeded(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
      // "+" and ⋮ stay inside the window at 200%.
      final screen = tester.getRect(find.byType(Scaffold).first);
      for (final key in ['money-accounts-create', 'money-accounts-menu']) {
        final button = tester.getRect(find.byKey(ValueKey(key)));
        expect(screen.contains(button.center), isTrue, reason: key);
        expect(button.right, lessThanOrEqualTo(screen.right));
      }
      await _menuItem(
        tester,
        AppLocalizations.of(tester.element(find.byType(MoneyAccountsBody)))
            .moneyAccountsReorder,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('cards and headers keep their minimum heights', (tester) async {
    await _pump(tester, _seeded());
    expect(
      tester.getSize(_card('T')).height,
      greaterThanOrEqualTo(accountCardMinHeight),
    );
    expect(
      tester.getSize(find.byType(AccountGroupHeader).first).height,
      greaterThanOrEqualTo(accountGroupHeaderMinHeight),
    );
    expect(accountGroupHeaderMinHeight, AppSpacing.minTouchTarget);
  });

  group('the net worth chart', () {
    /// Two accounts, one in debt, and a transaction two periods back, so
    /// there are three periods of data.
    MemoryLedgerServer threePeriods() {
      final server = MemoryLedgerServer();
      seedGroup(server, accountGroup('G', name: 'Nhóm'));
      seedAccount(
        server,
        account('A', name: 'Ví', groupId: 'G', initialBalance: vnd(10000000)),
      );
      seedAccount(
        server,
        account(
          'L',
          name: 'Vay',
          type: AccountType.loan,
          groupId: 'G',
          initialBalance: vnd(-50000000),
        ),
      );
      seedTransaction(
        server,
        income(
          'old',
          amount: vnd(1000),
          account: owned('A'),
          occurredOn: CalendarDay(2026, 9, 10),
        ),
      );
      return server;
    }

    final row = find.byKey(const ValueKey('net-worth-row'));

    testWidgets('is one summary row first; a tap opens the chart in place, '
        'with the legend and a table', (tester) async {
      await _pump(tester, threePeriods());

      final chart = find.byKey(const ValueKey('net-worth-chart'));
      expect(chart, findsOneWidget);
      expect(tester.getSize(row).height, greaterThanOrEqualTo(56));
      expect(find.byKey(const ValueKey('net-worth-lines')), findsNothing);
      expect(
        find.descendant(
          of: row,
          matching: find.text(
            heroFigureText(const Money(-39999000, 'VND'), AppLanguage.vi),
          ),
        ),
        findsOneWidget,
      );
      // Above the group headings, and the buttons are not in the content.
      expect(
        tester.getTopLeft(chart).dy,
        lessThan(tester.getTopLeft(find.text(vi.moneyAccountsTotal)).dy),
      );

      await tester.tap(row);
      await tester.pumpAndSettle();
      Finder legend(String key, int minor) => find.descendant(
        of: find.byKey(ValueKey('net-worth-legend-$key')),
        matching: find.text(_money(minor)),
      );
      expect(legend('net', -39999000), findsOneWidget);
      expect(legend('assets', 10001000), findsOneWidget);
      expect(legend('debt', 50000000), findsOneWidget);
      expect(find.text(vi.netWorthScopeNote), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('net-worth-toggle')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('net-worth-table')),
          matching: find.text(_money(-39999000)),
        ),
        findsWidgets,
      );
    });

    testWidgets('stays open for the session when the user comes back', (
      tester,
    ) async {
      final router = await _pump(tester, threePeriods());
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('net-worth-lines')), findsOneWidget);

      router.go('/accounts/A');
      await tester.pumpAndSettle();
      router.go(_path);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('net-worth-lines')), findsOneWidget);
    });

    testWidgets('with fewer than 3 periods there is only the row', (
      tester,
    ) async {
      await _pump(tester, _seeded());
      expect(find.byKey(const ValueKey('net-worth-row-summary')), findsOne);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('net-worth-chart')),
          matching: find.byIcon(Symbols.expand_more_rounded),
        ),
        findsNothing,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('net-worth-lines')), findsNothing);
    });
  });

  testWidgets('at 360 x 800 the first group heading is not below y = 330 (the '
      'Tài khoản · Quỹ segments of Story 4.19 sit above it), '
      'and the hidden group and the deleted entry stay at the end', (
    tester,
  ) async {
    final server = _seeded();
    seedAccount(server, account('X', deletedAt: DateTime.utc(2026, 11, 2)));
    await _pump(tester, server);
    // The net worth hero is taller than the one-line row it replaced.
    expect(tester.getTopLeft(_header('bank')).dy, lessThanOrEqualTo(330));
    final deleted = find.byKey(const ValueKey('deleted-accounts-entry'));
    await tester.scrollUntilVisible(
      deleted,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getTopLeft(deleted).dy,
      greaterThan(tester.getTopLeft(_header(hiddenSectionKey)).dy),
    );
  });

  testWidgets('S24 with the chart open, compact light golden', (tester) async {
    final server = _seeded();
    seedTransaction(
      server,
      income(
        'old',
        amount: vnd(1000),
        account: owned('T'),
        occurredOn: CalendarDay(2026, 9, 10),
      ),
    );
    await _pump(tester, server);
    await tester.tap(find.byKey(const ValueKey('net-worth-row')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/'
        'money_accounts_chart_open_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S24 compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/money_accounts_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  for (final (name, brightness, scale) in [
    ('accounts_net_worth_hero_compact', Brightness.light, 1.0),
    ('accounts_net_worth_hero_compact_dark', Brightness.dark, 1.0),
    ('accounts_net_worth_hero_compact_200', Brightness.light, 2.0),
  ]) {
    testWidgets('S24 net worth hero golden $name (Story 19.5)', (tester) async {
      await _pump(tester, _seeded(), brightness: brightness, textScale: scale);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  }

  testWidgets('S24 groups compact dark golden (Story 19.5)', (tester) async {
    await _pump(tester, _seeded(), brightness: Brightness.dark);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/accounts_groups_compact_dark.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
