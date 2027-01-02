import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

// Builders of accounts and transactions for domain tests.

final DateTime fixedMoment = DateTime.utc(2026, 11, 30, 3);
final CalendarDay fixedDay = CalendarDay(2026, 11, 30);

Money vnd(int minor) => Money(minor, 'VND');

Money usd(int minor) => Money(minor, 'USD');

AccountRef owned(String accountId) => AccountRef.owned(accountId);

Account account(
  String id, {
  String? name,
  Money? initialBalance,
  AccountType type = AccountType.bank,
  String? linkedAccountId,
  String? payingAccountId,
  int? statementDay,
  int? dueDay,
  String? groupId,
  int sortOrder = 0,
  bool hidden = false,
  bool includeInTotal = true,
  bool transferAsExpense = false,
  String? initialFxToMain,
  DateTime? deletedAt,
  AccountVisibility visibility = const AccountVisibility.shared(),
}) => Account(
  id: id,
  name: name ?? 'Account $id',
  type: type,
  initialBalance: initialBalance ?? vnd(0),
  visibility: visibility,
  groupId: groupId,
  linkedAccountId: linkedAccountId,
  payingAccountId: payingAccountId,
  statementDay: statementDay,
  dueDay: dueDay,
  sortOrder: sortOrder,
  hidden: hidden,
  includeInTotal: includeInTotal,
  transferAsExpense: transferAsExpense,
  initialFxToMain: initialFxToMain,
  deletedAt: deletedAt,
);

AccountGroup accountGroup(
  String id, {
  String? name,
  int sortOrder = 0,
  AccountType? defaultForType,
  DateTime? deletedAt,
  AccountVisibility visibility = const AccountVisibility.shared(),
}) => AccountGroup(
  id: id,
  visibility: visibility,
  name: name ?? 'Group $id',
  sortOrder: sortOrder,
  defaultForType: defaultForType,
  deletedAt: deletedAt,
);

Category category(
  String id, {
  String? name,
  CategoryKind kind = CategoryKind.expense,
  String? parentId,
  int sortOrder = 0,
  bool hidden = false,
  String? icon,
  DateTime? deletedAt,
  String? replacedBy,
}) => Category(
  id: id,
  name: name ?? 'Category $id',
  kind: kind,
  parentId: parentId,
  sortOrder: sortOrder,
  hidden: hidden,
  icon: icon,
  deletedAt: deletedAt,
  replacedBy: replacedBy,
);

Transaction income(
  String id, {
  required Money amount,
  String createdBy = 'u1',
  String note = '',
  AccountRef? account,
  String categoryId = 'salary',
  CalendarDay? occurredOn,
  DateTime? occurredAt,
  List<String> tags = const [],
  TransactionOrigin origin = TransactionOrigin.normal,
  String? fxToMain,
  String? eventId,
  DateTime? deletedAt,
}) => Transaction.income(
  id: id,
  amount: amount,
  occurredOn: occurredOn ?? fixedDay,
  occurredAt: occurredAt ?? fixedMoment,
  account: account ?? owned('A'),
  categoryId: categoryId,
  createdBy: createdBy,
  createdAt: fixedMoment,
  updatedBy: createdBy,
  note: note,
  editedAt: fixedMoment,
  tags: tags,
  origin: origin,
  fxToMain: fxToMain,
  eventId: eventId,
  deletedAt: deletedAt,
);

Transaction expense(
  String id, {
  required Money amount,
  String createdBy = 'u1',
  String note = '',
  AccountRef? account,
  String categoryId = 'food',
  CalendarDay? occurredOn,
  DateTime? occurredAt,
  List<String> tags = const [],
  TransactionOrigin origin = TransactionOrigin.normal,
  String? fxToMain,
  String? feeOf,
  String? eventId,
  DateTime? deletedAt,
}) => Transaction.expense(
  id: id,
  amount: amount,
  occurredOn: occurredOn ?? fixedDay,
  occurredAt: occurredAt ?? fixedMoment,
  account: account ?? owned('A'),
  categoryId: categoryId,
  createdBy: createdBy,
  createdAt: fixedMoment,
  updatedBy: createdBy,
  note: note,
  editedAt: fixedMoment,
  tags: tags,
  origin: origin,
  fxToMain: fxToMain,
  feeOf: feeOf,
  eventId: eventId,
  deletedAt: deletedAt,
);

/// The fee expense of [transferId], paid from [account].
Transaction fee(
  String id, {
  required String transferId,
  required Money amount,
  AccountRef? account,
  String createdBy = 'u1',
  CalendarDay? occurredOn,
  DateTime? occurredAt,
  DateTime? deletedAt,
}) => expense(
  id,
  amount: amount,
  account: account,
  occurredOn: occurredOn,
  occurredAt: occurredAt,
  deletedAt: deletedAt,
  createdBy: createdBy,
  categoryId: 'fees',
  origin: TransactionOrigin.fee,
  feeOf: transferId,
);

Transaction transfer(
  String id, {
  required Money amount,
  String createdBy = 'u1',
  String note = '',
  AccountRef? from,
  AccountRef? to,
  Money? toAmount,
  String? fxToMain,
  String? toFxToMain,
  CalendarDay? occurredOn,
  DateTime? occurredAt,
  TransactionOrigin origin = TransactionOrigin.normal,
  DateTime? deletedAt,
}) => Transaction.transfer(
  id: id,
  amount: amount,
  occurredOn: occurredOn ?? fixedDay,
  occurredAt: occurredAt ?? fixedMoment,
  from: from ?? owned('A'),
  to: to ?? owned('B'),
  toAmount: toAmount,
  fxToMain: fxToMain,
  toFxToMain: toFxToMain,
  createdBy: createdBy,
  createdAt: fixedMoment,
  updatedBy: createdBy,
  note: note,
  editedAt: fixedMoment,
  origin: origin,
  deletedAt: deletedAt,
);

TransactionTemplate template(
  String id, {
  String? name,
  TransactionKind kind = TransactionKind.expense,
  Money? amount,
  String accountId = 'wallet',
  String? toAccountId,
  String? categoryId,
  String note = '',
  List<String> tags = const [],
  int sortOrder = 0,
  DateTime? deletedAt,
}) => TransactionTemplate(
  id: id,
  name: name ?? 'Template $id',
  kind: kind,
  amount: amount,
  accountId: accountId,
  toAccountId: kind == TransactionKind.transfer ? toAccountId ?? 'bank' : null,
  categoryId: kind == TransactionKind.transfer ? null : categoryId ?? 'food',
  note: note,
  tags: tags,
  sortOrder: sortOrder,
  deletedAt: deletedAt,
);

/// A recurring rule: an expense of 2.000.000 ₫ from `wallet` every month
/// from 2026-01-05, shown on the day.
RecurringRule recurringRule(
  String id, {
  TransactionKind kind = TransactionKind.expense,
  Money? amount,
  String accountId = 'wallet',
  String? toAccountId,
  String? categoryId,
  String note = '',
  List<String> tags = const [],
  int interval = 1,
  RecurrenceUnit unit = RecurrenceUnit.month,
  CalendarDay? startOn,
  RecurrenceShowMode showMode = RecurrenceShowMode.onDay,
  CalendarDay? effectiveFrom,
  int version = 1,
  String createdBy = 'u1',
  DateTime? deletedAt,
}) => RecurringRule(
  id: id,
  kind: kind,
  amount: amount ?? vnd(2000000),
  accountId: accountId,
  toAccountId: kind == TransactionKind.transfer ? toAccountId ?? 'bank' : null,
  categoryId: kind == TransactionKind.transfer ? null : categoryId ?? 'food',
  note: note,
  tags: tags,
  interval: interval,
  unit: unit,
  startOn: startOn ?? CalendarDay(2026, 1, 5),
  showMode: showMode,
  effectiveFrom: effectiveFrom ?? startOn ?? CalendarDay(2026, 1, 5),
  version: version,
  createdBy: createdBy,
  deletedAt: deletedAt,
);

/// A budget of [categoryId] for the period labelled [periodLabel], with its
/// real ID (`budgetId`).
Budget budget(
  String categoryId,
  String periodLabel, {
  Money? amount,
  DateTime? deletedAt,
}) => Budget(
  id: budgetId(categoryId, periodLabel),
  categoryId: categoryId,
  periodLabel: periodLabel,
  amount: amount ?? vnd(5000000),
  deletedAt: deletedAt,
);

/// A day note [id] for the day [occurredOn] (`YYYY-MM-DD`).
DayNote dayNote(
  String id, {
  String occurredOn = '2026-12-05',
  String text = 'Sinh nhật mẹ',
  String? color,
  String createdBy = 'owner-uid',
  DateTime? editedAt,
  DateTime? deletedAt,
}) => DayNote(
  id: id,
  occurredOn: occurredOn,
  text: text,
  color: color,
  createdBy: createdBy,
  editedAt: editedAt ?? fixedMoment,
  deletedAt: deletedAt,
);

/// An event [id] (Story 15.1): a wedding on 2026-12-20 with no budget.
Event event(
  String id, {
  String name = 'Đám cưới An',
  EventType eventType = EventType.wedding,
  String? eventTypeLabel,
  CalendarDay? startsOn,
  CalendarDay? endsOn,
  String venue = 'Nhà hàng Hoa Sen',
  String vendorNotes = '',
  String notes = '',
  Money? budget,
  List<EventBudgetItem> budgetItems = const [],
  EventStatus status = EventStatus.planned,
  String createdBy = 'owner-uid',
  DateTime? editedAt,
  DateTime? deletedAt,
}) => Event(
  id: id,
  eventType: eventType,
  eventTypeLabel: eventTypeLabel,
  name: name,
  startsOn: startsOn ?? CalendarDay(2026, 12, 20),
  endsOn: endsOn,
  venue: venue,
  vendorNotes: vendorNotes,
  notes: notes,
  budget: budget,
  budgetItems: budgetItems,
  status: status,
  createdBy: createdBy,
  editedAt: editedAt ?? fixedMoment,
  deletedAt: deletedAt,
);

/// A guest [id] of event [eventId] (Story 15.1).
EventGuest eventGuest(
  String id, {
  String eventId = 'E',
  String name = 'Chú Ba',
  String relation = 'Họ hàng',
  Money? gift,
  int companions = 0,
  GuestAttendance attendance = GuestAttendance.unknown,
  GiftVia? giftVia,
  Money? giftGold,
  String? giftInKind,
  String note = '',
  String? importBatchId,
  String createdBy = 'owner-uid',
  DateTime? editedAt,
  DateTime? deletedAt,
}) => EventGuest(
  id: id,
  eventId: eventId,
  name: name,
  relation: relation,
  gift: gift ?? vnd(0),
  companions: companions,
  attendance: attendance,
  giftVia: giftVia,
  giftGold: giftGold,
  giftInKind: giftInKind,
  note: note,
  importBatchId: importBatchId,
  createdBy: createdBy,
  editedAt: editedAt ?? fixedMoment,
  deletedAt: deletedAt,
);

/// A receipt photo [id] of transaction [transactionId], by default in the
/// shared book and waiting for its upload (Story 11.4).
Attachment attachment(
  String id, {
  String transactionId = 'T',
  AttachmentStatus status = AttachmentStatus.pendingUpload,
  String? path,
  String? sourcePath,
  String? membershipId,
  String createdBy = 'u1',
  DateTime? editedAt,
  DateTime? deletedAt,
}) => Attachment(
  id: id,
  transactionId: transactionId,
  status: status,
  path: path ?? attachmentStoragePath('h1', membershipId, id),
  sourcePath: sourcePath,
  membershipId: membershipId,
  createdBy: createdBy,
  editedAt: editedAt ?? fixedMoment,
  deletedAt: deletedAt,
);
