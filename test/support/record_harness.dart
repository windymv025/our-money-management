import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/services/connectivity_service.dart';

import 'fake_auth_service.dart';
import 'fake_household_repository.dart';
import 'ledger_fixtures.dart';
import 'ledger_seed.dart';
import 'shell_harness.dart';

// Helpers of the record form tests (Story 3.8).

const ValueKey<String> recordKind = ValueKey('record-form-kind');
const ValueKey<String> recordAmount = ValueKey('record-form-amount');
const ValueKey<String> recordCategory = ValueKey('record-form-category');
const ValueKey<String> recordAccount = ValueKey('record-form-account');
const ValueKey<String> recordDate = ValueKey('record-form-date');
const ValueKey<String> recordDatePrev = ValueKey('record-form-date-prev');
const ValueKey<String> recordDateNext = ValueKey('record-form-date-next');
const ValueKey<String> recordNote = ValueKey('record-form-note');
const ValueKey<String> recordTags = ValueKey('record-form-tags');
const ValueKey<String> recordEvent = ValueKey('record-form-event');
const ValueKey<String> recordPhotos = ValueKey('record-form-photos');
const ValueKey<String> recordSave = ValueKey('record-form-save');
const ValueKey<String> recordSaveReason = ValueKey('record-form-save-reason');
const ValueKey<String> recordHideKeypad = ValueKey('record-form-hide-keypad');
const ValueKey<String> recordRestored = ValueKey('record-form-restored');
const ValueKey<String> fabRecordKey = ValueKey('fab-record');

/// The cash account "Ví" (250.000 ₫ to start with).
const String walletId = 'acc-wallet';

/// The bank account "Techcombank", in the group "Ngân hàng".
const String bankId = 'acc-bank';

/// The group "Ngân hàng".
const String bankGroupId = 'grp-bank';

/// The expense category "Ăn uống", parent of "Đi chợ".
const String foodId = 'cat-food';

/// The expense category "Đi chợ", under "Ăn uống".
const String marketId = 'cat-market';

/// The expense category "Đi lại", no subcategory.
const String travelId = 'cat-travel';

/// The hidden expense category "Quà".
const String giftId = 'cat-gift';

/// The income category "Lương".
const String salaryId = 'cat-salary';

/// Seeds [server] with the accounts and categories most record tests use:
/// "Ví" (no group), "Techcombank" in "Ngân hàng"; expense categories "Ăn
/// uống" (with "Đi chợ"), "Đi lại" and the hidden "Quà"; the income
/// category "Lương".
void seedRecordLedger(MemoryLedgerServer server) {
  seedGroup(server, accountGroup(bankGroupId, name: 'Ngân hàng'));
  seedAccount(
    server,
    account(
      walletId,
      name: 'Ví',
      type: AccountType.cash,
      initialBalance: vnd(250000),
    ),
  );
  seedAccount(
    server,
    account(
      bankId,
      name: 'Techcombank',
      groupId: bankGroupId,
      initialBalance: vnd(1000000),
    ),
  );
  seedCategory(server, category(foodId, name: 'Ăn uống'));
  seedCategory(server, category(marketId, name: 'Đi chợ', parentId: foodId));
  seedCategory(server, category(travelId, name: 'Đi lại', sortOrder: 1));
  seedCategory(
    server,
    category(giftId, name: 'Quà', sortOrder: 2, hidden: true),
  );
  seedCategory(
    server,
    category(salaryId, name: 'Lương', kind: CategoryKind.income),
  );
}

/// Seeds an expense of [testUser] on [accountId], so the form starts on
/// that account.
void seedLastUsed(MemoryLedgerServer server, String accountId) =>
    seedTransaction(
      server,
      expense(
        'tx-before',
        amount: vnd(10000),
        createdBy: testUser.uid,
        account: owned(accountId),
        categoryId: travelId,
      ),
    );

/// The shell on [location] with the ledger on [server], as [role]
/// ([HouseholdRole.owner] by default), the drafts in [drafts] (a new memory
/// repository by default), the household's [members] (by default the
/// `testMembers`, Lan taking private transfers) and [overrides] on top.
Future<GoRouter> pumpRecord(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  String location = '/book',
  Size size = compactSize,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  Locale locale = fallbackLocale,
  bool subcategoriesEnabled = true,
  ConnectivityService? connectivity,
  MemoryRecordDraftRepository? drafts,
  FakeHouseholdRepository? households,
  HouseholdMembersRepository? members,
  List<Override> overrides = const [],
  bool settle = true,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  brightness: brightness,
  locale: locale,
  households:
      households ??
      FakeHouseholdRepository.owner(
        testHousehold(role: role, subcategoriesEnabled: subcategoriesEnabled),
      ),
  ledger: MemoryLedgerBackend(server),
  members: members,
  connectivity: connectivity,
  overrides: [
    recordDraftRepositoryProvider.overrideWithValue(
      drafts ?? MemoryRecordDraftRepository(),
    ),
    ...overrides,
  ],
  settle: settle,
);

/// Opens S11 with the record button and lets it settle.
Future<void> openWithFab(WidgetTester tester) async {
  await tester.tap(find.byKey(fabRecordKey));
  await tester.pumpAndSettle();
}

/// The key of the numeric keypad that types [character] (`0-9`, `+`, `−`,
/// `×`, `÷`, `k` for `000`, and `,` or `.` for the decimal mark).
AmountKey amountKeyOf(String character) => switch (character) {
  '+' => AmountKey.plus,
  '−' || '-' => AmountKey.minus,
  '×' => AmountKey.times,
  '÷' => AmountKey.divide,
  'k' => AmountKey.tripleZero,
  ',' || '.' => AmountKey.decimal,
  _ => AmountKey.ofDigit(int.parse(character)),
};

/// Types [text] on the numeric keypad of the form.
Future<void> typeOnKeypad(WidgetTester tester, String text) async {
  for (final character in text.split('')) {
    final key = find.byKey(
      ValueKey('keypad-key-${amountKeyOf(character).name}'),
    );
    await tester.ensureVisible(key);
    await tester.pump();
    await tester.tap(key);
    await tester.pump();
  }
}

/// Taps [finder], bringing it into view first, and lets it settle.
Future<void> tapShown(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens a new transaction of [kind] as a person does: "+" (or "Ghi giao
/// dịch" in the sidebar), then the tab of the kind.
Future<void> openNewRecord(WidgetTester tester, TransactionKind kind) async {
  final fab = find.byKey(fabRecordKey);
  await tester.tap(
    fab.evaluate().isEmpty ? find.byKey(const ValueKey('sidebar-record')) : fab,
  );
  await tester.pumpAndSettle();
  if (kind == TransactionKind.expense) return;
  final control = tester.widget<SegmentedControl<TransactionKind>>(
    find.byKey(recordKind),
  );
  control.onSelected!(kind);
  await tester.pumpAndSettle();
}

/// Chooses category [id] in the category picker: opens it and taps its
/// tile, or for a subcategory, the tile of [parentId] then its row.
Future<void> chooseCategory(
  WidgetTester tester,
  String id, {
  String? parentId,
}) async {
  await tapShown(tester, find.byKey(recordCategory));
  if (parentId != null) {
    await tester.tap(find.byKey(ValueKey('category-picker-$parentId')));
    await tester.pumpAndSettle();
  }
  await tapShown(tester, find.byKey(ValueKey('category-picker-$id')));
}

/// Chooses the parent category [parentId] alone ("Chỉ" and its name).
Future<void> chooseParentOnly(WidgetTester tester, String parentId) async {
  await tapShown(tester, find.byKey(recordCategory));
  await tester.tap(find.byKey(ValueKey('category-picker-$parentId')));
  await tester.pumpAndSettle();
  await tapShown(tester, find.byKey(const ValueKey('category-picker-only')));
}

/// Chooses account [id] in the account picker.
Future<void> chooseAccount(WidgetTester tester, String id) async {
  await tapShown(tester, find.byKey(recordAccount));
  await tapShown(tester, find.byKey(ValueKey('account-picker-$id')));
}

/// The stored transactions of the shared book of [testHouseholdId].
List<Map<String, Object?>> storedTransactions(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/transactions/'))
      server.document(path)!,
];

/// The label of the Save button.
String saveLabel(WidgetTester tester) {
  final button = tester.widget<FilledButton>(find.byKey(recordSave));
  return (button.child! as Text).data!;
}

/// Whether the Save button is on.
bool saveEnabled(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(recordSave)).onPressed != null;

// Helpers of the transfer tests (Story 3.9).

const ValueKey<String> recordFrom = ValueKey('record-form-from');
const ValueKey<String> recordTo = ValueKey('record-form-to');
const ValueKey<String> recordSwap = ValueKey('record-form-swap');
const ValueKey<String> recordFee = ValueKey('record-form-fee');
const ValueKey<String> recordFeeSummary = ValueKey('record-form-fee-summary');
const ValueKey<String> recordFeeAmount = ValueKey('record-form-fee-amount');
const ValueKey<String> recordFeeCategory = ValueKey('record-form-fee-category');
const ValueKey<String> recordFeeCaption = ValueKey('record-form-fee-caption');

/// The e-wallet "MoMo", no group, nothing to start with.
const String momoId = 'acc-momo';

/// The expense category "Phí", the default fee category.
const String feeCategoryId = 'cat-fee';

/// Seeds what the transfer tests add to [seedRecordLedger]: the e-wallet
/// "MoMo" and, unless [withFeeCategory] is false, the expense category
/// "Phí".
void seedTransferLedger(
  MemoryLedgerServer server, {
  bool withFeeCategory = true,
}) {
  seedRecordLedger(server);
  seedAccount(
    server,
    account(momoId, name: 'MoMo', type: AccountType.eWallet, sortOrder: 1),
  );
  if (withFeeCategory) {
    seedCategory(server, category(feeCategoryId, name: 'Phí', sortOrder: 3));
  }
}

/// Chooses account [id] as the source of a transfer.
Future<void> chooseFrom(WidgetTester tester, String id) async {
  await tapShown(tester, find.byKey(recordFrom));
  await tapShown(tester, find.byKey(ValueKey('account-picker-$id')));
}

/// Chooses account [id] as the destination of a transfer.
Future<void> chooseTo(WidgetTester tester, String id) async {
  await tapShown(tester, find.byKey(recordTo));
  await tapShown(tester, find.byKey(ValueKey('account-picker-$id')));
}
