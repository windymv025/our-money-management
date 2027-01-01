// Pure functions over the transaction templates (Story 3.14): the order the
// templates screen and the record form show them in, and what the record form
// takes from a template.

import 'package:meta/meta.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';

/// Orders templates by `sortOrder`, then name, then ID.
int compareTemplates(TransactionTemplate a, TransactionTemplate b) {
  final byOrder = a.sortOrder.compareTo(b.sortOrder);
  if (byOrder != 0) return byOrder;
  final byName = a.name.compareTo(b.name);
  if (byName != 0) return byName;
  return a.id.compareTo(b.id);
}

/// The templates that are not deleted, in order ([compareTemplates]): the
/// templates screen (S31) and the record form list them so.
List<TransactionTemplate> liveTemplates(LedgerSnapshot snapshot) =>
    List.unmodifiable(
      snapshot.templates
          .where((template) => template.deletedAt == null)
          .toList()
        ..sort(compareTemplates),
    );

/// The values the record form starts with when opened from a template:
/// only those a new transaction may still use.
@immutable
final class TemplatePrefill {
  /// Creates the values.
  const new({
    required this.kind,
    this.amount,
    this.categoryId,
    this.accountId,
    this.toAccountId,
    this.note = '',
    this.tags = const [],
  });

  /// The kind of the template.
  final TransactionKind kind;

  /// The amount, or `null` when the template has none or its currency is
  /// not that of [accountId].
  final Money? amount;

  /// The category, when the category picker still offers it.
  final String? categoryId;

  /// The account (the source of a transfer), when a new transaction may
  /// still use it.
  final String? accountId;

  /// The destination of a transfer, when a new transaction may still use
  /// it and it is not the source.
  final String? toAccountId;

  /// The note.
  final String note;

  /// The tags.
  final List<String> tags;
}

/// What the record form takes from [template] (Story 3.14):
///
/// - the category only while the category picker offers it
///   ([offersCategory], with [subcategoriesEnabled]);
/// - the account, the source and the destination only while a new
///   transaction may use them ([pickableAccount]: live, not hidden; shared
///   funds included), the destination only when it is not the source;
/// - the amount only with an account filled in that has its currency;
/// - the kind, the note and the tags as they are.
TemplatePrefill templatePrefill(
  LedgerSnapshot snapshot,
  TransactionTemplate template, {
  required bool subcategoriesEnabled,
}) {
  final categoryId = template.categoryId;
  final account = pickableAccount(snapshot, template.accountId);
  final toAccountId = template.toAccountId;
  final to = toAccountId == null || toAccountId == account?.id
      ? null
      : pickableAccount(snapshot, toAccountId);
  final amount = template.amount;
  final sameCurrency = amount?.currency == account?.currency;
  return TemplatePrefill(
    kind: template.kind,
    amount: account != null && sameCurrency ? amount : null,
    categoryId:
        categoryId != null &&
            offersCategory(
              snapshot,
              categoryId,
              template.kind,
              subcategoriesEnabled: subcategoriesEnabled,
            )
        ? categoryId
        : null,
    accountId: account?.id,
    toAccountId: template.kind == TransactionKind.transfer ? to?.id : null,
    note: template.note,
    tags: List.unmodifiable(template.tags),
  );
}
