import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/private_fund_targets.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_form_screen.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/categories/categories_screen.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/record/record_pickers.dart';

import '../../support/account_picker_overrides.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';
import '../../support/theme_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

String _vnd(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

Finder _tile(String id) => find.byKey(ValueKey('category-picker-$id'));

Finder _accountRow(String id) => find.byKey(ValueKey('account-picker-$id'));

/// The value (or placeholder) shown by the picker field [key].
String _fieldValue(WidgetTester tester, Key key) {
  final field = tester.widget<RecordPickerField>(find.byKey(key));
  return field.value ?? field.placeholder;
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  late MemoryLedgerServer server;

  setUp(() {
    server = MemoryLedgerServer();
    seedRecordLedger(server);
  });

  group('category picker', () {
    testWidgets('the shown parents in a grid of 4, without hidden ones; a '
        'parent with subcategories opens them with a row back and "Chỉ '
        '<cha>"', (tester) async {
      await pumpRecord(tester, server, location: '/transaction/new/expense');
      await tapShown(tester, find.byKey(recordCategory));

      expect(find.text(vi.recordPickCategory), findsWidgets);
      expect(_tile(foodId), findsOneWidget);
      expect(_tile(travelId), findsOneWidget);
      expect(_tile(giftId), findsNothing);
      expect(find.text('Quà'), findsNothing);
      expect(find.text('Lương'), findsNothing);
      // Side by side on one row.
      expect(
        tester.getTopLeft(_tile(travelId)).dy,
        tester.getTopLeft(_tile(foodId)).dy,
      );
      expect(
        tester.getSize(_tile(foodId)).height,
        greaterThanOrEqualTo(categoryTileMinHeight),
      );

      await tester.tap(_tile(foodId));
      await tester.pumpAndSettle();
      expect(find.text(vi.recordCategoryOnly('Ăn uống')), findsOneWidget);
      expect(_tile(marketId), findsOneWidget);
      expect(_tile(travelId), findsNothing);
      // Back to the parents.
      await tester.tap(find.byKey(const ValueKey('category-picker-back')));
      await tester.pumpAndSettle();
      expect(_tile(travelId), findsOneWidget);

      await tester.tap(_tile(foodId));
      await tester.pumpAndSettle();
      await tester.tap(_tile(marketId));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPickerSheet), findsNothing);
      expect(_fieldValue(tester, recordCategory), 'Ăn uống › Đi chợ');

      // Open again: the parent shows chosen, the subcategory too.
      await tapShown(tester, find.byKey(recordCategory));
      final tile = tester.getSemantics(_tile(foodId));
      expect(tile, isSemantics(isSelected: true, isButton: true));
      await tester.tap(_tile(foodId));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(_tile(marketId)),
        isSemantics(isSelected: true, isButton: true),
      );
    });

    testWidgets('with "Danh mục con" off, a parent is chosen at once', (
      tester,
    ) async {
      await pumpRecord(
        tester,
        server,
        location: '/transaction/new/expense',
        subcategoriesEnabled: false,
      );
      await chooseCategory(tester, foodId);
      expect(_fieldValue(tester, recordCategory), 'Ăn uống');
    });

    testWidgets('from 150% text the parents are rows', (tester) async {
      await pumpRecord(
        tester,
        server,
        location: '/transaction/new/expense',
        textScale: 1.5,
      );
      await tapShown(tester, find.byKey(recordCategory));
      expect(
        find.descendant(
          of: find.byType(CategoryPickerSheet),
          matching: find.byType(PickerRow),
        ),
        findsNWidgets(2),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('closes with "Đóng", the scrim or Back, choosing nothing', (
      tester,
    ) async {
      await pumpRecord(tester, server, location: '/transaction/new/expense');
      await tapShown(tester, find.byKey(recordCategory));
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPickerSheet), findsNothing);

      await tapShown(tester, find.byKey(recordCategory));
      await tester.tapAt(const Offset(180, 20));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPickerSheet), findsNothing);

      await tapShown(tester, find.byKey(recordCategory));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPickerSheet), findsNothing);
      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(_fieldValue(tester, recordCategory), vi.recordPickCategory);
    });

    testWidgets('no income category in use: the owner gets "Mở Danh mục", '
        'which opens S30 over the form', (tester) async {
      final empty = MemoryLedgerServer();
      seedAccount(empty, account(walletId, name: 'Ví'));
      await pumpRecord(tester, empty, location: '/transaction/new/income');
      await tapShown(tester, find.byKey(recordCategory));
      expect(find.text(vi.recordNoCategoriesIncome), findsOneWidget);
      expect(find.text(vi.recordNoCategoriesOwnerBody), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('category-picker-open-categories')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CategoriesBody), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(RecordFormScreen), findsOneWidget);
    });

    testWidgets('no category in use: an editor is asked to ask the owner', (
      tester,
    ) async {
      final empty = MemoryLedgerServer();
      seedCategory(
        empty,
        category('c1', name: 'Ẩn', kind: CategoryKind.income, hidden: true),
      );
      await pumpRecord(
        tester,
        empty,
        role: HouseholdRole.editor,
        location: '/transaction/new/income',
      );
      await tapShown(tester, find.byKey(recordCategory));
      expect(find.text(vi.recordNoCategoriesIncome), findsOneWidget);
      expect(find.text(vi.recordNoCategoriesOthersBody), findsOneWidget);
      expect(
        find.byKey(const ValueKey('category-picker-open-categories')),
        findsNothing,
      );
    });

    group('height and search (Story 4.17)', () {
      /// Twelve more parents ("Mục 1" …), so the picker offers more than 12.
      void seedMany(MemoryLedgerServer server) {
        for (var i = 1; i <= 12; i++) {
          seedCategory(
            server,
            category('cat-extra-$i', name: 'Mục $i', sortOrder: 10 + i),
          );
        }
      }

      Finder search() => find.byKey(const ValueKey('category-picker-search'));

      testWidgets('opens at least 60% of the window tall', (tester) async {
        await pumpRecord(tester, server, location: '/transaction/new/expense');
        await tapShown(tester, find.byKey(recordCategory));
        final window = tester.getSize(find.byType(MaterialApp)).height;
        expect(
          tester.getSize(find.byType(BottomSheet)).height,
          greaterThanOrEqualTo(window * categorySheetInitialHeightFraction - 1),
        );
      });

      testWidgets('drags up to the whole window', (tester) async {
        await pumpRecord(tester, server, location: '/transaction/new/expense');
        await tapShown(tester, find.byKey(recordCategory));
        final window = tester.getSize(find.byType(MaterialApp)).height;
        final before = tester.getSize(find.byType(CategoryPickerSheet)).height;
        await tester.drag(_tile(foodId), const Offset(0, -600));
        await tester.pumpAndSettle();
        final after = tester.getSize(find.byType(CategoryPickerSheet)).height;
        expect(after, greaterThan(before));
        expect(after, lessThanOrEqualTo(window));
      });

      testWidgets('12 categories or fewer: no search field', (tester) async {
        await pumpRecord(tester, server, location: '/transaction/new/expense');
        await tapShown(tester, find.byKey(recordCategory));
        expect(search(), findsNothing);
      });

      testWidgets('more than 12: the search finds a parent or a child, '
          'without regard to diacritics', (tester) async {
        seedMany(server);
        await pumpRecord(tester, server, location: '/transaction/new/expense');
        await tapShown(tester, find.byKey(recordCategory));
        expect(search(), findsOneWidget);

        // A parent, typed without its diacritics.
        await tester.enterText(search(), 'an uong');
        await tester.pumpAndSettle();
        expect(_tile(foodId), findsOneWidget);
        // Its subcategory comes with it, as "parent › child".
        expect(_tile(marketId), findsOneWidget);
        expect(find.text('Ăn uống › Đi chợ'), findsOneWidget);
        expect(_tile(travelId), findsNothing);

        // A subcategory.
        await tester.enterText(search(), 'CHO');
        await tester.pumpAndSettle();
        expect(_tile(marketId), findsOneWidget);
        expect(_tile(foodId), findsNothing);

        await tester.tap(_tile(marketId));
        await tester.pumpAndSettle();
        expect(find.byType(CategoryPickerSheet), findsNothing);
        expect(_fieldValue(tester, recordCategory), 'Ăn uống › Đi chợ');
      });

      testWidgets('a query with no match says so; clearing it brings the '
          'grid back', (tester) async {
        seedMany(server);
        await pumpRecord(tester, server, location: '/transaction/new/expense');
        await tapShown(tester, find.byKey(recordCategory));
        await tester.enterText(search(), 'zzz');
        await tester.pumpAndSettle();
        expect(find.text(vi.recordCategorySearchEmpty), findsOneWidget);

        await tester.enterText(search(), '');
        await tester.pumpAndSettle();
        expect(find.text(vi.recordCategorySearchEmpty), findsNothing);
        expect(_tile(foodId), findsOneWidget);
      });

      testWidgets('category picker compact golden, with the search field', (
        tester,
      ) async {
        seedMany(server);
        await pumpRecord(tester, server, location: '/transaction/new/expense');
        await tapShown(tester, find.byKey(recordCategory));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            'goldens/${Platform.operatingSystem}/category_picker_compact.png',
          ),
        );
      }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
    });

    testWidgets('category picker light golden', (tester) async {
      await pumpRecord(tester, server, location: '/transaction/new/expense');
      await tapShown(tester, find.byKey(recordCategory));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/record_category_picker.png',
        ),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  });

  group('account picker', () {
    void seedMore() {
      seedAccount(
        server,
        account(
          'acc-card',
          name: 'Thẻ TCB',
          type: AccountType.debitCard,
          linkedAccountId: bankId,
          groupId: bankGroupId,
          sortOrder: 1,
        ),
      );
      seedAccount(
        server,
        account(
          'acc-fund',
          name: 'Quỹ du lịch',
          type: AccountType.fund,
          initialBalance: vnd(-50000),
        ),
      );
      seedAccount(server, account('acc-hidden', name: 'Cũ', hidden: true));
      seedAccount(
        server,
        account('acc-deleted', name: 'Đã xoá', deletedAt: seededAt),
      );
    }

    testWidgets('the accounts in their groups as on S24, each with its '
        'balance; hidden and deleted ones are not there', (tester) async {
      seedMore();
      await pumpRecord(tester, server, location: '/transaction/new/expense');
      await tapShown(tester, find.byKey(recordAccount));

      expect(find.text('Ngân hàng'), findsOneWidget);
      expect(find.text(vi.accountSectionUngrouped), findsOneWidget);
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      expect(top(find.text('Ngân hàng')), lessThan(top(_accountRow(bankId))));
      expect(top(_accountRow(bankId)), lessThan(top(_accountRow('acc-card'))));
      expect(
        top(_accountRow('acc-card')),
        lessThan(top(find.text(vi.accountSectionUngrouped))),
      );
      expect(_accountRow(walletId), findsOneWidget);
      expect(_accountRow('acc-fund'), findsOneWidget);
      expect(_accountRow('acc-hidden'), findsNothing);
      expect(_accountRow('acc-deleted'), findsNothing);
      // Balances: a debit card shows its bank's; a negative one has −.
      expect(
        find.descendant(
          of: _accountRow(bankId),
          matching: find.text(_vnd(1000000)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _accountRow('acc-card'),
          matching: find.text(_vnd(1000000)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _accountRow('acc-card'),
          matching: find.text(vi.accountDebitCardLine('Techcombank')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _accountRow('acc-fund'),
          matching: find.text(_vnd(-50000)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _accountRow('acc-fund'),
          matching: find.text(vi.accountTypeFund),
        ),
        findsOneWidget,
      );

      await tester.tap(_accountRow('acc-fund'));
      await tester.pumpAndSettle();
      expect(_fieldValue(tester, recordAccount), 'Quỹ du lịch');
      await tapShown(tester, find.byKey(recordAccount));
      expect(
        find.descendant(
          of: _accountRow('acc-fund'),
          matching: find.byIcon(Symbols.check_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets("the user's own private fund has the badge in place of its "
        'type line, and its owner label for screen readers (Story 6.1)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      seedPrivateAccount(
        server,
        account(
          'acc-private',
          name: 'Tiết kiệm',
          type: AccountType.fund,
          initialBalance: vnd(70000),
          visibility: const AccountVisibility.private(testMembershipId),
        ),
      );
      await pumpRecord(tester, server, location: '/transaction/new/expense');
      await tapShown(tester, find.byKey(recordAccount));
      final row = _accountRow('acc-private');
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: row, matching: find.byType(PrivateFundBadge)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text(vi.accountTypeFund)),
        findsNothing,
      );
      expect(
        find.descendant(of: row, matching: find.text(_vnd(70000))),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(vi.privateFundOwnerLabel('Tiết kiệm'))),
        findsOneWidget,
      );
      handle.dispose();
    });

    group("other members' private funds (Story 6.3)", () {
      final snapshot = LedgerSnapshot(
        accounts: [account(walletId, name: 'Ví', type: AccountType.cash)],
      );
      const targets = [
        PrivateFundTarget(membershipId: 'm-an', uid: 'u-an', displayName: 'An'),
        PrivateFundTarget(
          membershipId: 'm-lan',
          uid: 'u-lan',
          displayName: 'Lan',
        ),
      ];

      Future<void> pumpSheet(
        WidgetTester tester, {
        List<PrivateFundTarget> memberFunds = targets,
        String? disabledId,
      }) async {
        setUpTestView(tester);
        await tester.pumpWidget(
          ProviderScope(
            overrides: accountPickerOverrides(snapshot),
            child: themedApp(
              home: Scaffold(
                body: AccountPickerSheet(
                  language: AppLanguage.vi,
                  canCreate: true,
                  disabledId: disabledId,
                  disabledReason: disabledId == null ? null : vi.recordToIsFrom,
                  memberFunds: memberFunds,
                  selectedMemberFund: 'm-lan',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Finder memberRow(String membershipId) =>
          find.byKey(ValueKey('account-picker-member-$membershipId'));

      testWidgets('a last group, one row per member: the name, the hidden '
          'line, no balance; read as one sentence', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpSheet(tester);
        expect(find.text(vi.recordMemberFundsSection), findsOneWidget);
        expect(
          tester.getTopLeft(find.text(vi.recordMemberFundsSection)).dy,
          greaterThan(tester.getTopLeft(_accountRow(walletId)).dy),
        );
        for (final name in ['An', 'Lan']) {
          expect(find.text(vi.bookPrivateFundOf(name)), findsOneWidget);
        }
        expect(find.text(vi.recordMemberFundSubtitle), findsNWidgets(2));
        expect(
          find.descendant(
            of: memberRow('m-an'),
            matching: find.byType(MoneyText),
          ),
          findsNothing,
        );
        expect(tester.widget<PickerRow>(memberRow('m-lan')).selected, isTrue);
        expect(
          tester.getSemantics(memberRow('m-an')),
          isSemantics(
            label: vi.recordMemberFundSpoken('An'),
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            hasSelectedState: true,
            hasTapAction: true,
          ),
        );
        handle.dispose();
      });

      testWidgets('with only the off account and member funds: no "needs '
          'another" sentence', (tester) async {
        await pumpSheet(tester, disabledId: walletId);
        expect(
          find.byKey(const ValueKey('account-picker-needs-another')),
          findsNothing,
        );
      });

      testWidgets('without member funds: no group', (tester) async {
        await pumpSheet(tester, memberFunds: const []);
        expect(find.text(vi.recordMemberFundsSection), findsNothing);
      });

      test('a member fund choice reads back its membership', () {
        expect(memberFundOf(memberFundChoice('m-lan')), 'm-lan');
        expect(memberFundOf(walletId), isNull);
        expect(memberFundOf(createAccountChoice), isNull);
        expect(memberFundOf(null), isNull);
      });
    });

    group('offers (Story 6.2)', () {
      // "Ví" with no group; "Techcombank" and "Thẻ TCB" in "Ngân hàng".
      final snapshot = LedgerSnapshot(
        accounts: [
          account(walletId, name: 'Ví', type: AccountType.cash),
          account(bankId, name: 'Techcombank', groupId: bankGroupId),
          account('acc-card', name: 'Thẻ TCB', groupId: bankGroupId),
        ],
        accountGroups: [accountGroup(bankGroupId, name: 'Ngân hàng')],
      );

      Future<void> pumpSheet(
        WidgetTester tester, {
        required bool Function(Account) offers,
        String? disabledId,
      }) async {
        setUpTestView(tester);
        await tester.pumpWidget(
          ProviderScope(
            overrides: accountPickerOverrides(snapshot),
            child: themedApp(
              home: Scaffold(
                body: AccountPickerSheet(
                  language: AppLanguage.vi,
                  canCreate: true,
                  disabledId: disabledId,
                  disabledReason: disabledId == null ? null : vi.recordToIsFrom,
                  offers: offers,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      testWidgets('accounts not offered are left out, and so is a section '
          'left empty', (tester) async {
        await pumpSheet(tester, offers: (account) => account.id == walletId);
        expect(_accountRow(walletId), findsOneWidget);
        expect(_accountRow(bankId), findsNothing);
        expect(_accountRow('acc-card'), findsNothing);
        expect(find.text('Ngân hàng'), findsNothing);
        expect(find.text(vi.accountSectionUngrouped), findsOneWidget);
      });

      testWidgets('a section keeps only its offered accounts', (tester) async {
        await pumpSheet(tester, offers: (account) => account.id != bankId);
        expect(find.text('Ngân hàng'), findsOneWidget);
        expect(_accountRow('acc-card'), findsOneWidget);
        expect(_accountRow(bankId), findsNothing);
        expect(_accountRow(walletId), findsOneWidget);
      });

      testWidgets('nothing offered: the empty state', (tester) async {
        await pumpSheet(tester, offers: (_) => false);
        expect(find.text(vi.emptyMoneyAccountsTitle), findsOneWidget);
        expect(find.text('Ngân hàng'), findsNothing);
      });

      testWidgets('only the off account offered: the "needs another" '
          'sentence', (tester) async {
        await pumpSheet(
          tester,
          offers: (account) => account.id == walletId,
          disabledId: walletId,
        );
        expect(
          find.byKey(const ValueKey('account-picker-needs-another')),
          findsOneWidget,
        );
      });

      testWidgets('another account offered: no "needs another" sentence', (
        tester,
      ) async {
        await pumpSheet(
          tester,
          offers: (account) => account.id != bankId,
          disabledId: walletId,
        );
        expect(
          find.byKey(const ValueKey('account-picker-needs-another')),
          findsNothing,
        );
      });
    });

    testWidgets('no account yet: the owner creates one on S25 and comes '
        'back with it chosen', (tester) async {
      final empty = MemoryLedgerServer();
      seedCategory(empty, category(travelId, name: 'Đi lại'));
      await pumpRecord(tester, empty);
      await openWithFab(tester);
      await tapShown(tester, find.byKey(recordAccount));
      expect(find.text(vi.emptyMoneyAccountsTitle), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('account-picker-create')));
      await tester.pumpAndSettle();

      expect(find.byType(AccountFormScreen), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('account-form-name')),
        'Ví mới',
      );
      await tester.tap(find.byKey(const ValueKey('account-form-save')));
      await tester.pumpAndSettle();

      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(_fieldValue(tester, recordAccount), 'Ví mới');
    });

    testWidgets('no account yet: an editor reads why, with no button', (
      tester,
    ) async {
      await pumpRecord(
        tester,
        MemoryLedgerServer(),
        role: HouseholdRole.editor,
        location: '/transaction/new/expense',
      );
      await tapShown(tester, find.byKey(recordAccount));
      expect(find.text(vi.recordNoAccountsOthersBody), findsOneWidget);
      expect(find.byKey(const ValueKey('account-picker-create')), findsNothing);
    });

    testWidgets('choosing an account in another currency changes the '
        'currency of the amount', (tester) async {
      seedAccount(
        server,
        account('acc-usd', name: 'Chase', initialBalance: usd(10000)),
      );
      await pumpRecord(tester, server, location: '/transaction/new/expense');
      await typeOnKeypad(tester, '12');
      await chooseAccount(tester, 'acc-usd');
      await chooseCategory(tester, travelId);
      expect(
        saveLabel(tester),
        vi.recordSaveAmount(
          formatMoney(const Money(1200, 'USD'), AppLanguage.vi),
        ),
      );
    });

    testWidgets('on an expanded window the sheet is at most 560 wide', (
      tester,
    ) async {
      await pumpRecord(
        tester,
        server,
        size: expandedSize,
        location: '/transaction/new/expense',
      );
      await tapShown(tester, find.byKey(recordAccount));
      expect(
        tester.getSize(find.byType(AccountPickerSheet)).width,
        lessThanOrEqualTo(pickerSheetMaxWidth),
      );
    });

    testWidgets('account picker light golden', (tester) async {
      seedMore();
      await pumpRecord(tester, server, location: '/transaction/new/expense');
      await chooseAccount(tester, walletId);
      await tapShown(tester, find.byKey(recordAccount));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/record_account_picker.png',
        ),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  });
}
