import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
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
  Money? initialBalance,
  AccountType type = AccountType.bank,
  String? linkedAccountId,
  bool hidden = false,
  bool includeInTotal = true,
  DateTime? deletedAt,
}) => Account(
  id: id,
  name: 'Account $id',
  type: type,
  initialBalance: initialBalance ?? vnd(0),
  visibility: const AccountVisibility.shared(),
  linkedAccountId: linkedAccountId,
  hidden: hidden,
  includeInTotal: includeInTotal,
  deletedAt: deletedAt,
);

Transaction income(
  String id, {
  required Money amount,
  AccountRef? account,
  String categoryId = 'salary',
  CalendarDay? occurredOn,
  DateTime? occurredAt,
  List<String> tags = const [],
  TransactionOrigin origin = TransactionOrigin.normal,
  String? fxToMain,
  DateTime? deletedAt,
}) => Transaction.income(
  id: id,
  amount: amount,
  occurredOn: occurredOn ?? fixedDay,
  occurredAt: occurredAt ?? fixedMoment,
  account: account ?? owned('A'),
  categoryId: categoryId,
  createdBy: 'u1',
  createdAt: fixedMoment,
  updatedBy: 'u1',
  editedAt: fixedMoment,
  tags: tags,
  origin: origin,
  fxToMain: fxToMain,
  deletedAt: deletedAt,
);

Transaction expense(
  String id, {
  required Money amount,
  AccountRef? account,
  String categoryId = 'food',
  CalendarDay? occurredOn,
  DateTime? occurredAt,
  List<String> tags = const [],
  TransactionOrigin origin = TransactionOrigin.normal,
  String? fxToMain,
  String? feeOf,
  DateTime? deletedAt,
}) => Transaction.expense(
  id: id,
  amount: amount,
  occurredOn: occurredOn ?? fixedDay,
  occurredAt: occurredAt ?? fixedMoment,
  account: account ?? owned('A'),
  categoryId: categoryId,
  createdBy: 'u1',
  createdAt: fixedMoment,
  updatedBy: 'u1',
  editedAt: fixedMoment,
  tags: tags,
  origin: origin,
  fxToMain: fxToMain,
  feeOf: feeOf,
  deletedAt: deletedAt,
);

/// The fee expense of [transferId], paid from [account].
Transaction fee(
  String id, {
  required String transferId,
  required Money amount,
  AccountRef? account,
}) => expense(
  id,
  amount: amount,
  account: account,
  categoryId: 'fees',
  origin: TransactionOrigin.fee,
  feeOf: transferId,
);

Transaction transfer(
  String id, {
  required Money amount,
  AccountRef? from,
  AccountRef? to,
  Money? toAmount,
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
  toFxToMain: toFxToMain,
  createdBy: 'u1',
  createdAt: fixedMoment,
  updatedBy: 'u1',
  editedAt: fixedMoment,
  origin: origin,
  deletedAt: deletedAt,
);
