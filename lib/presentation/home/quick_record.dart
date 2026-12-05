import 'dart:async';

import 'package:material_symbols_icons/material_symbols_icons.dart';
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

/// The text scale from which a quick record button puts its icon above its
/// name instead of before it.
const double quickRecordStackedTextScale = 1.5;

/// Home's "Ghi nhanh": the three DESIGN `quick-record-button`s Chi, Thu and
/// Chuyển khoản on a panel shading from `surface-container-low` to
/// `surface-container-high`.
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
            const SizedBox(width: AppSpacing.spaceSm),
            button(TransactionKind.transfer, _transfer),
          ],
        ),
      ),
    );
  }
}

/// DESIGN `quick-record-button`: an icon in the colour of [kind] (neutral
/// for a transfer) and its name ("Chi", "Thu", "Chuyển khoản") in
/// `label-md` on `surface-container-lowest`, at least
/// [quickRecordButtonMinHeight] tall. From [quickRecordStackedTextScale]
/// the icon sits above the name, so three buttons fit side by side.
class QuickRecordButton extends StatelessWidget {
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final icon = ExcludeSemantics(
      child: Icon(
        switch (kind) {
          TransactionKind.income => Symbols.arrow_downward_rounded,
          TransactionKind.expense => Symbols.arrow_upward_rounded,
          TransactionKind.transfer => Symbols.swap_horiz_rounded,
        },
        size: quickRecordIconSize,
        color: switch (kind) {
          TransactionKind.income => colors.incomeText,
          TransactionKind.expense => colors.expenseText,
          TransactionKind.transfer => colors.transfer,
        },
      ),
    );
    final label = Text(
      transactionKindLabel(l10n, kind),
      textAlign: TextAlign.center,
      style: AppTypography.labelMd.copyWith(color: colors.onSurface),
    );
    final stacked =
        MediaQuery.textScalerOf(context).scale(10) / 10 >=
        quickRecordStackedTextScale;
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
                  child: stacked
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            icon,
                            const SizedBox(height: AppSpacing.spaceXs),
                            label,
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            icon,
                            const SizedBox(width: AppSpacing.spaceSm),
                            Flexible(child: label),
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
