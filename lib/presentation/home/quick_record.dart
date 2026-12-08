import 'dart:async';

import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/record_button.dart';
import 'package:our_money/presentation/record/open_record_form.dart';

/// Home's "Ghi nhanh": the three DESIGN `quick-record-button`s, "+ Ghi khoản
/// chi" (primary), "+ Thu" and "⇄ Chuyển khoản" (secondary), each as wide as
/// its label and start-aligned, on one line when they fit, otherwise the
/// primary on line 1 and the two secondary on line 2 ([RecordButtonRow]).
/// There is no shared panel behind them.
/// Each opens S11 on its tab ([openRecordForm]) and gets the focus back when
/// the form closes. Shown only to a member who may record transactions.
class QuickRecordPanel extends StatefulWidget {
  /// Creates the panel.
  const new({super.key});

  @override
  State<QuickRecordPanel> createState() => _QuickRecordPanelState();
}

class _QuickRecordPanelState extends State<QuickRecordPanel> {
  final FocusNode _expense = FocusNode(debugLabel: 'quick-record-expense');
  final FocusNode _income = FocusNode(debugLabel: 'quick-record-income');
  final FocusNode _transfer = FocusNode(debugLabel: 'quick-record-transfer');

  @override
  void dispose() {
    _expense.dispose();
    _income.dispose();
    _transfer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    QuickRecordButton button(TransactionKind kind, FocusNode focusNode) =>
        QuickRecordButton(
          key: ValueKey('quick-record-${kind.wireName}'),
          kind: kind,
          focusNode: focusNode,
          onPressed: () => unawaited(
            openRecordForm(context, kind: kind, returnFocus: focusNode),
          ),
        );
    return RecordButtonRow(
      buttons: [
        button(TransactionKind.expense, _expense),
        button(TransactionKind.income, _income),
        button(TransactionKind.transfer, _transfer),
      ],
    );
  }
}

/// One DESIGN `quick-record-button`: a [RecordButton] with the `add` icon
/// (`swap_horiz` for a transfer) and the name of [kind] ("Ghi khoản chi" as
/// the primary button, "Thu" and "Chuyển khoản" as secondary buttons); screen
/// readers read "Ghi khoản chi", "Ghi khoản thu", "Ghi Chuyển khoản".
class QuickRecordButton extends RecordButtonBase {
  /// Creates the button of [kind].
  const new({
    super.key,
    required this.kind,
    required this.onPressed,
    this.focusNode,
  });

  /// Income, expense or transfer.
  final TransactionKind kind;

  /// Opens the record form.
  final VoidCallback onPressed;

  /// The focus of the button, given back when the form closes.
  final FocusNode? focusNode;

  RecordButton _button(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (kind) {
      TransactionKind.expense => RecordButton(
        label: l10n.quickRecordExpense,
        semanticLabel: l10n.quickRecordExpenseSemantics,
        icon: Symbols.add_rounded,
        onPressed: onPressed,
        focusNode: focusNode,
      ),
      TransactionKind.income => RecordButton(
        label: l10n.quickRecordIncome,
        semanticLabel: l10n.quickRecordIncomeSemantics,
        icon: Symbols.add_rounded,
        style: RecordButtonStyle.secondary,
        onPressed: onPressed,
        focusNode: focusNode,
      ),
      TransactionKind.transfer => RecordButton(
        label: l10n.recordKindTransfer,
        semanticLabel: l10n.quickRecordTransferSemantics,
        icon: Symbols.swap_horiz_rounded,
        style: RecordButtonStyle.secondary,
        onPressed: onPressed,
        focusNode: focusNode,
      ),
    };
  }

  @override
  double naturalWidth(BuildContext context) =>
      _button(context).naturalWidth(context);

  @override
  Widget build(BuildContext context) => _button(context);
}
