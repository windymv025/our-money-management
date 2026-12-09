import 'package:our_money/domain/ledger/ledger_rules.dart';

/// What a Money Manager export cannot carry, so the owner sets it up again
/// after the import (Story 9.3, FR-30).
enum RedoItem {
  /// The settings of each credit or debit card (S25).
  cardSettings(linked: true),

  /// "Include in total" of each account (S25).
  includeInTotal(linked: true),

  /// "Transfer counts as expense" of each account (S25).
  transferAsExpense(linked: true),

  /// The installments still running (S27, attach installments).
  installments(linked: true),

  /// The recurring transactions (S32).
  recurring(linked: true),

  /// The templates (S31).
  templates(linked: true),

  /// The budgets (the budget tab of the reports, Story 10.1).
  budgets(linked: true),

  /// The notes of a day (Story 11.3): opens the book at the Notes view.
  dayNotes(linked: true),

  /// The photos of transactions (Story 11.4): an import brings none, so they
  /// are attached again on each transaction; shown as text.
  photos(linked: false);

  new({required this.linked});

  /// Whether a screen exists to open for the item.
  final bool linked;
}

/// How many recurring rules, templates, installment plans, budgets and day
/// notes a household has, to tell what the owner added after an import.
final class RedoCounts {
  /// Creates counts.
  const new({
    this.recurring = 0,
    this.templates = 0,
    this.installments = 0,
    this.budgets = 0,
    this.dayNotes = 0,
  });

  /// Live recurring rules.
  final int recurring;

  /// Live templates.
  final int templates;

  /// Live installment plans.
  final int installments;

  /// Live budgets.
  final int budgets;

  /// Live day notes.
  final int dayNotes;
}

/// Counts the live (not deleted) rules, templates, plans, budgets and day
/// notes of [snapshot].
RedoCounts redoCountsOf(LedgerSnapshot snapshot) => RedoCounts(
  recurring: snapshot.recurringRules.where((r) => r.deletedAt == null).length,
  templates: snapshot.templates.where((t) => t.deletedAt == null).length,
  installments: snapshot.installmentPlans
      .where((p) => p.deletedAt == null)
      .length,
  budgets: snapshot.budgets.where((b) => b.deletedAt == null).length,
  dayNotes: snapshot.dayNotes.where((n) => n.deletedAt == null).length,
);

/// The items to redo, in the order shown.
const List<RedoItem> redoItems = RedoItem.values;

/// Whether [item] counts as done: the owner ticked it, or the household has
/// more recurring rules, templates, installment plans, budgets or day notes now
/// ([current]) than when the import ended ([baseline]), which is what saving
/// the target screen leaves behind.
bool redoItemDone(
  RedoItem item, {
  required Set<RedoItem> ticked,
  required RedoCounts baseline,
  required RedoCounts current,
}) {
  if (ticked.contains(item)) return true;
  return switch (item) {
    RedoItem.recurring => current.recurring > baseline.recurring,
    RedoItem.templates => current.templates > baseline.templates,
    RedoItem.installments => current.installments > baseline.installments,
    RedoItem.budgets => current.budgets > baseline.budgets,
    RedoItem.dayNotes => current.dayNotes > baseline.dayNotes,
    _ => false,
  };
}
