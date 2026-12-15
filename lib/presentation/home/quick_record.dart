import 'dart:async';

import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Home's "Ghi nhanh": the three DESIGN `quick-entry-tile`s Chi · Thu ·
/// Chuyển, equal in width, always on one row (at most
/// [QuickEntryTileTokens.expandedMaxWidth] wide and start-aligned on an
/// expanded window). The three tiles have one height, which grows with the
/// text. There is no shared panel behind them.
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
    final wide = windowClassOf(context) == WindowClass.expanded;
    QuickEntryTile tile(TransactionKind kind, FocusNode focusNode) =>
        QuickEntryTile(
          key: ValueKey('quick-record-${kind.wireName}'),
          kind: kind,
          wide: wide,
          focusNode: focusNode,
          onPressed: () => unawaited(
            openRecordForm(context, kind: kind, returnFocus: focusNode),
          ),
        );
    // Kept: three tiles, as tall as the tallest label.
    final row = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: tile(TransactionKind.expense, _expense)),
          const SizedBox(width: AppSpacing.spaceSm),
          Expanded(child: tile(TransactionKind.income, _income)),
          const SizedBox(width: AppSpacing.spaceSm),
          Expanded(child: tile(TransactionKind.transfer, _transfer)),
        ],
      ),
    );
    if (!wide) return row;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: QuickEntryTileTokens.expandedMaxWidth,
        ),
        child: row,
      ),
    );
  }
}

/// One DESIGN `quick-entry-tile`: a button with a round icon and the name of
/// [kind]. Chi has a solid `expense` circle and a tinted tile and border, Thu
/// a light `income` circle, Chuyển a light `primary` circle, all on a white
/// card (Calm Layers). On a compact or
/// medium window the circle is above a short label; with [wide] (an expanded
/// window) it is left of the full label. Screen readers read "Ghi khoản chi",
/// "Ghi khoản thu", "Ghi Chuyển khoản" as a button; the tile has no selected
/// state and the focus shows only the `focus-ring`.
class QuickEntryTile extends StatelessWidget {
  /// Creates the tile of [kind].
  const new({
    super.key,
    required this.kind,
    required this.onPressed,
    this.wide = false,
    this.focusNode,
  });

  /// Income, expense or transfer.
  final TransactionKind kind;

  /// Opens the record form.
  final VoidCallback onPressed;

  /// Whether the icon sits left of the label (an expanded window).
  final bool wide;

  /// The focus of the tile, given back when the form closes.
  final FocusNode? focusNode;

  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(AppRadius.lg),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = dark
        ? QuickEntryTileTokens.tintOpacityDark
        : QuickEntryTileTokens.tintOpacity;
    final (
      label,
      semanticLabel,
      icon,
      circle,
      glyph,
      labelColor,
    ) = switch (kind) {
      TransactionKind.expense => (
        wide ? l10n.quickRecordExpense : l10n.quickEntryExpenseShort,
        l10n.quickRecordExpenseSemantics,
        Symbols.remove_rounded,
        colors.expense,
        colors.surfaceContainerLowest,
        colors.expenseText,
      ),
      TransactionKind.income => (
        l10n.quickRecordIncome,
        l10n.quickRecordIncomeSemantics,
        Symbols.add_rounded,
        colors.income.withValues(alpha: tint),
        colors.incomeText,
        colors.onSurface,
      ),
      TransactionKind.transfer => (
        wide ? l10n.recordKindTransfer : l10n.quickEntryTransferShort,
        l10n.quickRecordTransferSemantics,
        Symbols.sync_alt_rounded,
        colors.primary.withValues(alpha: tint),
        colors.primary,
        colors.onSurface,
      ),
    };
    final expense = kind == TransactionKind.expense;
    final shape = RoundedRectangleBorder(
      borderRadius: _radius,
      side: BorderSide(
        color: expense
            ? colors.expense.withValues(
                alpha: QuickEntryTileTokens.expenseTileBorderOpacity,
              )
            : colors.outlineVariant,
      ),
    );
    final iconCircle = DecoratedBox(
      decoration: BoxDecoration(color: circle, shape: BoxShape.circle),
      child: SizedBox.square(
        dimension: QuickEntryTileTokens.iconDiameter,
        child: Icon(
          icon,
          size: QuickEntryTileTokens.iconGlyphSize,
          weight: QuickEntryTileTokens.iconGlyphWeight,
          color: glyph,
        ),
      ),
    );
    final text = Text(
      label,
      style: AppTypography.labelLg.copyWith(color: labelColor),
      textAlign: wide ? TextAlign.start : TextAlign.center,
    );
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      child: FocusRing(
        borderRadius: _radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: _radius,
            boxShadow: context.appElevation.level1,
          ),
          child: Material(
            // A white card (Calm Layers); Chi keeps its tint over the white.
            color: expense
                ? Color.alphaBlend(
                    colors.expense.withValues(
                      alpha: dark
                          ? QuickEntryTileTokens
                                .expenseTileBackgroundOpacityDark
                          : QuickEntryTileTokens.expenseTileBackgroundOpacity,
                    ),
                    colors.surfaceContainerLowest,
                  )
                : colors.surfaceContainerLowest,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              focusNode: focusNode,
              customBorder: shape,
              focusColor: Colors.transparent,
              hoverColor: labelColor.withValues(
                alpha: QuickEntryTileTokens.hoverOpacity,
              ),
              highlightColor: labelColor.withValues(
                alpha: QuickEntryTileTokens.pressedOpacity,
              ),
              splashColor: labelColor.withValues(
                alpha: QuickEntryTileTokens.pressedOpacity,
              ),
              child: ExcludeSemantics(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: wide
                        ? QuickEntryTileTokens.expandedMinHeight
                        : QuickEntryTileTokens.minHeight,
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: wide
                          ? AppSpacing.spaceMd
                          : AppSpacing.spaceXs,
                      vertical: AppSpacing.spaceSmMd,
                    ),
                    child: wide
                        ? Row(
                            children: [
                              iconCircle,
                              const SizedBox(width: AppSpacing.spaceSm),
                              Flexible(child: text),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              iconCircle,
                              const SizedBox(height: AppSpacing.spaceXs),
                              text,
                            ],
                          ),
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
