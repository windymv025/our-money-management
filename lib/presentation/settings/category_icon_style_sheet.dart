import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/record/record_pickers.dart'
    show PickerSheetFrame, pickerSheetConstraintsOf, pickerSheetMaxWidth;
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// The icons of the preview row of each style (Story 4.21): Ăn uống, Đi lại,
/// Giải trí, Lương and a transfer, as `(catalog key, kind)`; a `null` key is
/// the transfer.
const List<({String? key, TransactionKind kind})> categoryIconStylePreview = [
  (key: 'fork-knife', kind: TransactionKind.expense),
  (key: 'bus', kind: TransactionKind.expense),
  (key: 'game-controller', kind: TransactionKind.expense),
  (key: 'money', kind: TransactionKind.income),
  (key: null, kind: TransactionKind.transfer),
];

/// The name of [style] in the language of [l10n].
String categoryIconStyleNameOf(
  AppLocalizations l10n,
  CategoryIconStyle style,
) => switch (style) {
  CategoryIconStyle.byCategory => l10n.categoryIconStyleByCategory,
  CategoryIconStyle.byKind => l10n.categoryIconStyleByKind,
  CategoryIconStyle.mono => l10n.categoryIconStyleMono,
};

String _helperOf(AppLocalizations l10n, CategoryIconStyle style) =>
    switch (style) {
      CategoryIconStyle.byCategory => l10n.categoryIconStyleByCategoryHelper,
      CategoryIconStyle.byKind => l10n.categoryIconStyleByKindHelper,
      CategoryIconStyle.mono => l10n.categoryIconStyleMonoHelper,
    };

/// Opens the choice of the category icon style (Story 4.21): a bottom sheet
/// on compact and medium windows, a dialog on expanded ones, three radio rows
/// with the style in use ([selected]) checked, each with a preview of five
/// real icons drawn in that style. Closes with the style chosen; choosing the
/// checked one, or "Đóng", closes it with `null`.
Future<CategoryIconStyle?> showCategoryIconStyleSheet(
  BuildContext context, {
  required CategoryIconStyle selected,
}) {
  final l10n = AppLocalizations.of(context);
  if (windowClassOf(context) == WindowClass.expanded) {
    return showDialog<CategoryIconStyle>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.settingsCategoryIconStyleRow),
        content: SizedBox(
          width: pickerSheetMaxWidth,
          child: SingleChildScrollView(child: _StyleList(selected: selected)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).commonClose),
          ),
        ],
      ),
    );
  }
  return showAppModalBottomSheet<CategoryIconStyle>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: pickerSheetConstraintsOf(context),
    builder: (context) => PickerSheetFrame(
      title: l10n.settingsCategoryIconStyleRow,
      child: _StyleList(selected: selected),
    ),
  );
}

class _StyleList extends StatelessWidget {
  const new({required this.selected});

  final CategoryIconStyle selected;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final style in CategoryIconStyle.values)
        _StyleRow(style: style, selected: style == selected),
    ],
  );
}

/// One style: its name (with "Mặc định" on the default), its description, the
/// preview row, and a check mark when in use.
class _StyleRow extends StatelessWidget {
  const new({required this.style, required this.selected});

  final CategoryIconStyle style;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: MergeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: FocusRing(
            borderRadius: radius,
            child: InkWell(
              key: ValueKey('category-icon-style-${style.wireName}'),
              onTap: () => Navigator.of(context).pop(selected ? null : style),
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: settingsChoiceRowMinHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.spaceSm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              categoryIconStyleNameOf(l10n, style),
                              style: AppTypography.bodyLg.copyWith(
                                color: colors.onSurface,
                                fontWeight: selected ? FontWeight.w700 : null,
                              ),
                            ),
                            if (style == CategoryIconStyle.byCategory)
                              Text(
                                l10n.categoryIconStyleDefaultLabel,
                                style: AppTypography.bodySm.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            Text(
                              _helperOf(l10n, style),
                              style: AppTypography.bodySm.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.spaceXs),
                            // Decoration: the name and the description say
                            // all there is to say.
                            ExcludeSemantics(
                              child: Wrap(
                                key: ValueKey(
                                  'category-icon-style-preview-'
                                  '${style.wireName}',
                                ),
                                spacing: AppSpacing.spaceSm,
                                runSpacing: AppSpacing.spaceSm,
                                children: [
                                  for (final sample in categoryIconStylePreview)
                                    if (sample.key == null)
                                      CategoryIcon.transfer(style: style)
                                    else
                                      CategoryIcon(
                                        sample.key!,
                                        kind: sample.kind,
                                        iconKey: sample.key,
                                        style: style,
                                      ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceMd),
                      if (selected)
                        Icon(Symbols.check_rounded, color: colors.primary)
                      else
                        const SizedBox.square(dimension: 24),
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
