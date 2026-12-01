import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Minimum height of a quick record button (DESIGN `quick-record-button`
/// `minHeight`).
const double quickRecordButtonMinHeight = 48;

/// Size of the icon of a quick record button (DESIGN `quick-record-button`
/// `iconSize`).
const double quickRecordIconSize = 18;

/// Home's "Ghi nhanh": the two DESIGN `quick-record-button`s Chi and Thu on
/// a panel shading from `surface-container-low` to `surface-container-high`.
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

  @override
  void dispose() {
    _expense.dispose();
    _income.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    Widget button(TransactionKind kind, FocusNode focusNode) => Expanded(
      child: QuickRecordButton(
        key: ValueKey('quick-record-${kind.wireName}'),
        kind: kind,
        focusNode: focusNode,
        onPressed: () => unawaited(
          openRecordForm(context, kind: kind, returnFocus: focusNode),
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        gradient: LinearGradient(
          colors: [colors.surfaceContainerLow, colors.surfaceContainerHigh],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceSm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            button(TransactionKind.expense, _expense),
            const SizedBox(width: AppSpacing.spaceSm),
            button(TransactionKind.income, _income),
          ],
        ),
      ),
    );
  }
}

/// DESIGN `quick-record-button`: an icon in the colour of [kind] and its
/// name ("Chi", "Thu") in `label-md` on `surface-container-lowest`, at least
/// [quickRecordButtonMinHeight] tall.
class QuickRecordButton extends StatelessWidget {
  /// Creates the button of [kind].
  const new({
    super.key,
    required this.kind,
    required this.onPressed,
    this.focusNode,
  });

  /// Income or expense.
  final TransactionKind kind;

  /// Opens the record form.
  final VoidCallback onPressed;

  /// The focus of the button, given back when the form closes.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final income = kind == TransactionKind.income;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: FocusRing(
          borderRadius: radius,
          child: Material(
            color: colors.surfaceContainerLowest,
            borderRadius: radius,
            child: InkWell(
              onTap: onPressed,
              focusNode: focusNode,
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: quickRecordButtonMinHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.spaceSm),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          income ? Icons.arrow_downward : Icons.arrow_upward,
                          size: quickRecordIconSize,
                          color: income
                              ? colors.incomeText
                              : colors.expenseText,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Flexible(
                        child: Text(
                          transactionKindLabel(l10n, kind),
                          style: AppTypography.labelMd.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
