// The transaction template use cases (Story 3.14, FR-16): create, edit and
// delete. The owner and editors write templates; the screen and the rules
// check the role.

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transaction_zone.dart';

/// What the template form sends to save a template.
@immutable
final class TemplateDraft {
  /// Creates a draft.
  const new({
    required this.kind,
    required this.name,
    required this.accountId,
    this.amount,
    this.toAccountId,
    this.categoryId,
    this.note = '',
    this.tags = const [],
  });

  /// Income, expense or transfer; fixed once the template exists.
  final TransactionKind kind;

  /// The name as typed; trimmed when saved.
  final String name;

  /// The amount, or `null` when the template has none.
  final Money? amount;

  /// The account of an income or expense, the source of a transfer.
  final String accountId;

  /// The destination of a transfer.
  final String? toAccountId;

  /// The category of an income or expense.
  final String? categoryId;

  /// The note as typed; trimmed when saved.
  final String note;

  /// The tags as typed; trimmed, blanks and repeats dropped when saved.
  final List<String> tags;
}

/// The live templates of [snapshot], in no order.
Iterable<TransactionTemplate> _live(LedgerSnapshot snapshot) =>
    snapshot.templates.where((template) => template.deletedAt == null);

/// The `sortOrder` a new template takes: after every live template; 0 when
/// there is none.
int nextTemplateOrder(LedgerSnapshot snapshot) {
  var next = 0;
  for (final template in _live(snapshot)) {
    if (template.sortOrder + 1 > next) next = template.sortOrder + 1;
  }
  return next;
}

/// The live template [id] of [snapshot]: [NotFoundFailure] when there is
/// none, [InvalidDataFailure] when it is deleted.
Result<TransactionTemplate, Failure> _liveTemplate(
  LedgerSnapshot snapshot,
  String id,
) {
  final template = snapshot.template(id);
  if (template == null) return const Err(NotFoundFailure());
  if (template.deletedAt != null) return const Err(InvalidDataFailure());
  return Ok(template);
}

/// The account [id] when a template may use it: one a new transaction may
/// use ([pickableAccount]), or one of [kept] (the accounts the template has
/// now, in either field, so ⇄ keeps them) as long as it is not deleted.
/// It is an account of the shared book or a private fund of the signed-in
/// member (the snapshot holds no other member's funds).
Account? _templateAccount(
  LedgerSnapshot snapshot,
  String id,
  Set<String> kept,
) {
  final account =
      pickableAccount(snapshot, id) ??
      (kept.contains(id) ? snapshot.account(id) : null);
  if (account == null || account.deletedAt != null) return null;
  return account;
}

/// Whether [template] lives in the private zone of the signed-in member:
/// its account or its destination is one of their private funds
/// ([isOwnPrivate]). Otherwise it lives in the shared book.
bool _isPrivateTemplate(
  LedgerSnapshot snapshot,
  TransactionTemplate template,
) =>
    isOwnPrivate(snapshot, template.accountId) ||
    (template.toAccountId != null &&
        isOwnPrivate(snapshot, template.toAccountId!));

/// Saves a new template or the edit of one (the owner and editors).
///
/// [InvalidDataFailure], with nothing written, when:
///
/// - the shape is not valid ([validateTemplate]): name, category and
///   destination by kind, amount;
/// - the kind of an edited template changes (it never does);
/// - the account (the source of a transfer) or the destination cannot be
///   used: not one a new transaction may use, unless the template has it
///   now (as its account or its destination) and it is not deleted;
/// - the category cannot take a new transaction of the kind
///   ([isPickableCategory]), unless it is the one the template has now;
/// - the amount is in another currency than the account, or the
///   destination of a transfer has another currency than the source.
///
/// The accounts may be in the shared book or private funds of the signed-in
/// member; a template with such a fund lives in their private zone, any
/// other in the shared book (AD-3, Story 6.2).
///
/// A new template goes last ([nextTemplateOrder]); an edited one keeps its
/// place and kind. The name and the note are trimmed, the tags trimmed
/// without blanks and repeats. An edit that keeps the zone updates the
/// template; one that moves it to the other zone deletes it and creates a
/// new template (a new ID, the same place) in the other zone, in one write.
/// [NotFoundFailure] for an edited template the snapshot does not have.
/// Nothing is written when nothing changed.
final class SaveTemplate {
  /// Creates the use case writing through [_writer]; [newId] makes the IDs
  /// of new templates (UUID v7 by default).
  const new(this._writer, {this._newId});

  final LedgerWriter _writer;
  final String Function()? _newId;

  /// Saves [draft] as a new template ([templateId] `null`) or as the edit
  /// of template [templateId].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required TemplateDraft draft,
    String? templateId,
  }) async {
    TransactionTemplate? before;
    if (templateId != null) {
      switch (_liveTemplate(snapshot, templateId)) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          before = value;
      }
      if (before.kind != draft.kind) return const Err(InvalidDataFailure());
    }

    final kept = {?before?.accountId, ?before?.toAccountId};
    final account = _templateAccount(snapshot, draft.accountId, kept);
    if (account == null) return const Err(InvalidDataFailure());
    final amount = draft.amount;
    if (amount != null && amount.currency != account.currency) {
      return const Err(InvalidDataFailure());
    }
    final transfer = draft.kind == TransactionKind.transfer;
    final toAccountId = draft.toAccountId;
    if (transfer && toAccountId != null) {
      final to = _templateAccount(snapshot, toAccountId, kept);
      if (to == null || to.currency != account.currency) {
        return const Err(InvalidDataFailure());
      }
    }
    final categoryId = draft.categoryId;
    if (!transfer &&
        categoryId != null &&
        !isKeptCategory(snapshot, categoryId, before?.categoryId) &&
        !isPickableCategory(snapshot, categoryId, draft.kind)) {
      return const Err(InvalidDataFailure());
    }

    final template = TransactionTemplate(
      id: before?.id ?? (_newId ?? newId)(),
      name: draft.name.trim(),
      kind: draft.kind,
      amount: amount,
      accountId: draft.accountId,
      toAccountId: transfer ? toAccountId : null,
      categoryId: transfer ? null : categoryId,
      note: draft.note.trim(),
      tags: normalizeTags(draft.tags),
      sortOrder: before?.sortOrder ?? nextTemplateOrder(snapshot),
    );
    if (validateTemplate(template).isErr) {
      return const Err(InvalidDataFailure());
    }
    if (before == null) {
      return await _write([LedgerOperation(TemplateChange.create(template))]);
    }
    if (template == before) return const Ok(null);
    if (_isPrivateTemplate(snapshot, template) !=
        _isPrivateTemplate(snapshot, before)) {
      // A template never moves between zones: the old one is deleted and a
      // new one, with a new ID, takes its place in the other zone.
      return await _write([
        LedgerOperation(TemplateChange.delete(before)),
        LedgerOperation(
          TemplateChange.create(template.copyWith(id: (_newId ?? newId)())),
        ),
      ]);
    }
    return await _write([
      LedgerOperation(TemplateChange.update(before: before, after: template)),
    ]);
  }

  Future<Result<void, Failure>> _write(List<LedgerOperation> operations) async {
    final result = await _writer.write(operations);
    return result.map((_) {});
  }
}

/// Soft-deletes a live template (the owner and editors). The app has no
/// trash or restore for templates.
///
/// [NotFoundFailure] when the snapshot has no template of that ID,
/// [InvalidDataFailure] when it is already deleted.
final class DeleteTemplate {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Deletes template [templateId].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String templateId,
  }) async {
    final TransactionTemplate stored;
    switch (_liveTemplate(snapshot, templateId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        stored = value;
    }
    final result = await _writer.write([
      LedgerOperation(TemplateChange.delete(stored)),
    ]);
    return result.map((_) {});
  }
}

/// Every template use case of Story 3.14, on one writer.
final class TemplateUseCases {
  /// Creates the use cases writing through [writer]; [newId] makes the IDs
  /// of new templates (UUID v7 by default).
  new(LedgerWriter writer, {String Function()? newId})
    : save = SaveTemplate(writer, newId: newId),
      delete = DeleteTemplate(writer);

  /// See [SaveTemplate].
  final SaveTemplate save;

  /// See [DeleteTemplate].
  final DeleteTemplate delete;
}
