import 'dart:async';

import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/presentation/theme/color_themes.dart'
    show defaultColorScheme;
import 'package:our_money/services/file_sharer.dart';

import 'fake_household_repository.dart';
import 'fake_members_repository.dart';
import 'ledger_fixtures.dart';
import 'ledger_seed.dart';
import 'shell_harness.dart';

// Helpers of the book tests (Story 3.10).

/// A compact window tall enough to build the search field, the filter
/// chips, the Period card and three rows of the day list (Story 4.5).
const Size tallCompactSize = Size(360, 1000);

/// An expanded window tall enough to build the search field, the filter
/// chips, the Period card and the rows of the book table (Story 4.5).
const Size tallExpandedSize = Size(1280, 1000);

/// The day of [testNow], a Tuesday: "Thứ Ba, 24/11/2026".
final CalendarDay bookToday = CalendarDay(2026, 11, 24);

/// The day before [bookToday].
final CalendarDay bookYesterday = CalendarDay(2026, 11, 23);

/// [day] at [hour]:[minute] on the device clock, in UTC (as stored).
DateTime localAt(CalendarDay day, int hour, [int minute = 0]) =>
    DateTime(day.year, day.month, day.day, hour, minute).toUtc();

/// The account "Ví".
const String bookWalletId = 'acc-wallet';

/// The account "Techcombank".
const String bookBankId = 'acc-bank';

/// The account "MoMo".
const String bookMomoId = 'acc-momo';

/// The category "Ăn uống".
const String bookFoodId = 'cat-food';

/// The category "Đi chợ", under "Ăn uống".
const String bookMarketId = 'cat-market';

/// The income category "Lương".
const String bookSalaryId = 'cat-salary';

/// The expense category "Phí".
const String bookFeeCategoryId = 'cat-fee';

/// The expense of the matrix: 392.000 ₫ "Ăn uống › Đi chợ" from "Ví" at
/// 20:05 today, note "Chợ", by Lan.
final Transaction bookExpense =
    expense(
      'tx-chi',
      amount: vnd(392000),
      categoryId: bookMarketId,
      account: owned(bookWalletId),
      occurredOn: bookToday,
      occurredAt: localAt(bookToday, 20, 5),
      note: 'Chợ',
      createdBy: 'uid-lan',
    ).copyWith(
      createdAt: localAt(bookToday, 20, 6),
      editedAt: localAt(bookToday, 20, 6),
    );

/// The income of the matrix: 5.000.000 ₫ "Lương" into "Techcombank" at
/// 09:00 today, by the user (Minh).
final Transaction bookIncome =
    income(
      'tx-thu',
      amount: vnd(5000000),
      categoryId: bookSalaryId,
      account: owned(bookBankId),
      occurredOn: bookToday,
      occurredAt: localAt(bookToday, 9),
      createdBy: 'test-uid',
    ).copyWith(
      createdAt: localAt(bookToday, 9, 1),
      editedAt: localAt(bookToday, 9, 1),
    );

/// The transfer of the matrix: 2.000.000 ₫ "Techcombank" → "MoMo" at 18:30
/// today, by the user, with [bookFee].
final Transaction bookTransfer =
    transfer(
      'tx-ck',
      amount: vnd(2000000),
      from: owned(bookBankId),
      to: owned(bookMomoId),
      occurredOn: bookToday,
      occurredAt: localAt(bookToday, 18, 30),
      createdBy: 'test-uid',
    ).copyWith(
      createdAt: localAt(bookToday, 18, 31),
      editedAt: localAt(bookToday, 18, 31),
    );

/// The fee of [bookTransfer]: 3.300 ₫ "Phí" from "Techcombank".
final Transaction bookFee =
    expense(
      'tx-ck-fee',
      amount: vnd(3300),
      categoryId: bookFeeCategoryId,
      account: owned(bookBankId),
      occurredOn: bookToday,
      occurredAt: localAt(bookToday, 18, 30),
      origin: TransactionOrigin.fee,
      feeOf: 'tx-ck',
      createdBy: 'test-uid',
    ).copyWith(
      createdAt: localAt(bookToday, 18, 31),
      editedAt: localAt(bookToday, 18, 31),
    );

/// The accounts and categories of the book tests.
final List<Account> bookAccounts = [
  account(bookWalletId, name: 'Ví', type: AccountType.cash),
  account(bookBankId, name: 'Techcombank'),
  account(bookMomoId, name: 'MoMo', type: AccountType.eWallet),
];

/// The categories of the book tests.
final List<Category> bookCategories = [
  category(bookFoodId, name: 'Ăn uống'),
  category(bookMarketId, name: 'Đi chợ', parentId: bookFoodId),
  category(bookSalaryId, name: 'Lương', kind: CategoryKind.income),
  category(bookFeeCategoryId, name: 'Phí', sortOrder: 3),
];

/// The ledger of the book tests with [transactions] (by default the
/// matrix day: [bookExpense], [bookIncome], [bookTransfer], [bookFee])
/// and [extraAccounts] next to [bookAccounts].
LedgerSnapshot bookLedger([
  List<Transaction>? transactions,
  List<Account> extraAccounts = const [],
]) => LedgerSnapshot(
  accounts: [...bookAccounts, ...extraAccounts],
  categories: bookCategories,
  transactions:
      transactions ?? [bookExpense, bookIncome, bookTransfer, bookFee],
);

/// The ledger state of the open household, set by the test: [emit] a new
/// one at any time.
final class TestLedger {
  /// Starts with [snapshot], loaded unless [loaded] is false.
  new(LedgerSnapshot snapshot, {bool loaded = true})
    : _current = LedgerState(snapshot: snapshot, loaded: loaded);

  LedgerState? _current;
  final StreamController<LedgerState?> _changes = StreamController.broadcast();

  /// The state now.
  LedgerState? get current => _current;

  /// Sets the state to [snapshot] (loaded unless [loaded] is false).
  void emit(LedgerSnapshot snapshot, {bool loaded = true}) {
    _current = LedgerState(snapshot: snapshot, loaded: loaded);
    _changes.add(_current);
  }

  Stream<LedgerState?> _watch() async* {
    yield _current;
    yield* _changes.stream;
  }

  /// The override of [ledgerStateProvider] with this ledger.
  Override get override => ledgerStateProvider.overrideWith((_) => _watch());
}

/// A members repository whose members never load.
final class SilentMembersRepository extends FakeMembersRepository {
  final StreamController<List<HouseholdMember>> _never = StreamController();

  @override
  Stream<List<HouseholdMember>> watchMembers(String householdId) =>
      _never.stream;
}

/// The shell on [location] (the book by default) with [ledger] (by default
/// the matrix day), as [role] (the owner by default), with [pending]
/// changes and [members] (by default [testMembers]), exported files handed
/// to [fileSharer] (by default a fake). [households], when given, replaces
/// the owner's household of [role].
Future<GoRouter> pumpBook(
  WidgetTester tester, {
  TestLedger? ledger,
  String location = '/book',
  Size size = compactSize,
  HouseholdRole role = HouseholdRole.owner,
  Locale locale = const Locale('vi'),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  FlexScheme colorTheme = defaultColorScheme,
  MemoryPendingChangesRepository? pending,
  HouseholdMembersRepository? members,
  FakeHouseholdRepository? households,
  FileSharer? fileSharer,
  List<Override> overrides = const [],
  bool settle = true,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  locale: locale,
  textScale: textScale,
  brightness: brightness,
  colorTheme: colorTheme,
  households:
      households ?? FakeHouseholdRepository.owner(testHousehold(role: role)),
  pendingChanges: pending,
  members: members,
  fileSharer: fileSharer,
  overrides: [(ledger ?? TestLedger(bookLedger())).override, ...overrides],
  settle: settle,
);

/// The row of transaction [id] in the book list.
Finder bookRow(String id) => find.byKey(ValueKey('book-row-$id'));

/// The row of transaction [id] in Home's recent transactions.
Finder homeRecentRow(String id) => find.byKey(ValueKey('home-recent-$id'));

/// The vertical scrollable of the book (the day list, the weeks, the table):
/// not the sideways ones of the pinned header (the view switcher, the chips).
Finder get bookScrollable => find
    .byWidgetPredicate(
      (widget) => widget is Scrollable && widget.axis == Axis.vertical,
    )
    .first;

/// Scrolls the book list until [finder] is built and visible.
Future<void> scrollBookTo(WidgetTester tester, Finder finder) =>
    tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('book-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );

// Helpers of the edit, delete and trash tests (Story 3.11).

/// A memory server with [bookAccounts], [bookCategories] and
/// [transactions] (by default the matrix day).
MemoryLedgerServer bookServer([List<Transaction>? transactions]) {
  final server = MemoryLedgerServer();
  for (final item in bookAccounts) {
    seedAccount(server, item);
  }
  for (final item in bookCategories) {
    seedCategory(server, item);
  }
  for (final item
      in transactions ?? [bookExpense, bookIncome, bookTransfer, bookFee]) {
    seedTransaction(server, item);
  }
  return server;
}

/// An expense [id] of 10.000 ₫ "Ăn uống" from "Ví" on [day] at [hour], by
/// the user.
Transaction bookExpenseAt(String id, CalendarDay day, int hour) => expense(
  id,
  amount: vnd(10000),
  categoryId: bookFoodId,
  account: owned(bookWalletId),
  occurredOn: day,
  occurredAt: localAt(day, hour),
  note: 'Ghi chú $id',
  createdBy: 'test-uid',
).copyWith(createdAt: localAt(day, hour), editedAt: localAt(day, hour));

/// The stored document of transaction [id] of the shared book.
Map<String, Object?>? storedTransaction(MemoryLedgerServer server, String id) =>
    server.document('households/$testHouseholdId/transactions/$id');

/// Whether the primary focus is [finder] or inside it.
bool hasFocusIn(Finder finder) {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  final target = finder.evaluate().single;
  if (focused == target) return true;
  var found = false;
  focused.visitAncestorElements((element) {
    found = element == target;
    return !found;
  });
  return found;
}

/// Deletes the transaction open in S12: "Xoá", then "Xoá" in the dialog.
Future<void> deleteFromDetail(WidgetTester tester) async {
  // The snackbar of an earlier delete floats over the bottom action bar.
  tester
      .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
      .hideCurrentSnackBar();
  await tester.pumpAndSettle();
  final delete = find.byKey(const ValueKey('transaction-detail-delete'));
  await tester.ensureVisible(delete);
  await tester.pumpAndSettle();
  await tester.tap(delete);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('transaction-delete-confirm')));
  await tester.pumpAndSettle();
}
