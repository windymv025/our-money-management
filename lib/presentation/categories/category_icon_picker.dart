import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Side of a tile of the icon grid (DESIGN `category-icon-picker`).
const double categoryIconTileSize = 48;

/// Columns of the icon grid on a compact window; wider windows have
/// `categoryIconPickerWideColumns`.
const int categoryIconPickerColumns = 6;

/// Columns of the icon grid on a medium or expanded window.
const int categoryIconPickerWideColumns = 8;

/// How long the icon grid waits after the last key before it filters.
const Duration categoryIconSearchDebounce = Duration(milliseconds: 150);

/// The key of the tile of icon [key] in the picker.
ValueKey<String> categoryIconTileKey(String key) =>
    ValueKey('category-icon-tile-$key');

/// The key of the "Không icon" tile of the picker.
const ValueKey<String> categoryIconNoneKey = ValueKey('category-icon-none');

/// The key of the search field of the picker.
const ValueKey<String> categoryIconSearchKey = ValueKey('category-icon-search');

/// The name of the group [group] of the picker.
String categoryIconGroupLabel(AppLocalizations l10n, CategoryIconGroup group) =>
    switch (group) {
      CategoryIconGroup.food => l10n.categoryIconGroupFood,
      CategoryIconGroup.transport => l10n.categoryIconGroupTransport,
      CategoryIconGroup.home => l10n.categoryIconGroupHome,
      CategoryIconGroup.shopping => l10n.categoryIconGroupShopping,
      CategoryIconGroup.health => l10n.categoryIconGroupHealth,
      CategoryIconGroup.education => l10n.categoryIconGroupEducation,
      CategoryIconGroup.fun => l10n.categoryIconGroupFun,
      CategoryIconGroup.family => l10n.categoryIconGroupFamily,
      CategoryIconGroup.income => l10n.categoryIconGroupIncome,
      CategoryIconGroup.other => l10n.categoryIconGroupOther,
    };

/// The name of catalog icon [entry] in the language of [context].
String categoryIconName(BuildContext context, CategoryIconEntry entry) =>
    Localizations.localeOf(context).languageCode == 'vi'
    ? entry.nameVi
    : entry.nameEn;

/// Whether [entry] matches [query]: either name or the key holds it, in
/// lower case and without Vietnamese diacritics. An empty query matches all.
bool categoryIconMatches(String key, CategoryIconEntry entry, String query) {
  final needle = foldForSearch(query.trim()).text;
  if (needle.isEmpty) return true;
  return key.contains(needle) ||
      foldForSearch(entry.nameVi).text.contains(needle) ||
      foldForSearch(entry.nameEn).text.contains(needle);
}

/// What the picker returns when the user chooses: `key` is the icon, or
/// `null` for "Không icon". Dismissing the sheet returns `null` instead of
/// a choice.
typedef CategoryIconChoice = ({String? key});

/// Opens the `category-icon-picker` sheet; [current] is the key now chosen.
Future<CategoryIconChoice?> showCategoryIconPicker(
  BuildContext context, {
  required String? current,
  required TransactionKind kind,
}) => showAppModalBottomSheet<CategoryIconChoice>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: pickerSheetConstraintsOf(context),
  builder: (context) => CategoryIconPickerSheet(current: current, kind: kind),
);

/// The content of the `category-icon-picker` (UX-DR408): a search field
/// (vi, en), the "Không icon" tile, then the icons by group in a grid of
/// 6 columns (8 on wider windows). The chosen tile has a 2 px `primary`
/// border and a check badge.
class CategoryIconPickerSheet extends StatefulWidget {
  /// Creates the sheet; [current] is the key now chosen, or `null`.
  const new({super.key, required this.current, required this.kind});

  /// The key now chosen, or `null` for none.
  final String? current;

  /// The kind of the category being edited: the tiles are coloured for it.
  final TransactionKind kind;

  @override
  State<CategoryIconPickerSheet> createState() =>
      _CategoryIconPickerSheetState();
}

class _CategoryIconPickerSheetState extends State<CategoryIconPickerSheet> {
  final TextEditingController _query = TextEditingController();

  /// The query the grid is filtered by: it follows the field after the user
  /// stops typing for [categoryIconSearchDebounce], so a burst of keys
  /// filters once and the rest of the sheet never rebuilds.
  final ValueNotifier<String> _applied = ValueNotifier('');

  /// Waits [categoryIconSearchDebounce] after each key (a plain timer, so it
  /// runs whatever the ticker mode is).
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _query.addListener(() {
      if (_query.text == _applied.value) return;
      _debounce?.cancel();
      _debounce = Timer(
        categoryIconSearchDebounce,
        () => _applied.value = _query.text,
      );
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _applied.dispose();
    _query.dispose();
    super.dispose();
  }

  void _choose(String? key) => Navigator.of(context).pop((key: key));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: PickerSheetFrame(
        title: l10n.categoryIconPickerTitle,
        header: TextField(
          key: categoryIconSearchKey,
          controller: _query,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: l10n.categoryIconPickerSearch,
            prefixIcon: const Icon(Symbols.search_rounded),
          ),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: _NoIconTile(
              key: categoryIconNoneKey,
              selected: widget.current == null,
              onTap: () => _choose(null),
            ),
          ),
          ValueListenableBuilder<String>(
            valueListenable: _applied,
            builder: (context, query, _) => _iconGroups(context, query),
          ),
        ],
      ),
    );
  }

  /// The groups of icons that match [query]: a heading and a lazy grid each.
  Widget _iconGroups(BuildContext context, String query) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final columns = windowClassOf(context) == WindowClass.compact
        ? categoryIconPickerColumns
        : categoryIconPickerWideColumns;
    final slivers = <Widget>[];
    for (final MapEntry(key: group, value: keys)
        in categoryIconGroups.entries) {
      final tiles = [
        for (final key in keys)
          if (categoryIconMatches(key, categoryIcons[key]!, query)) key,
      ];
      if (tiles.isEmpty) continue;
      slivers
        ..add(
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.spaceMd,
                bottom: AppSpacing.spaceXs,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  categoryIconGroupLabel(l10n, group),
                  style: AppTypography.labelLg.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        )
        ..add(
          SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: AppSpacing.spaceXs,
              crossAxisSpacing: AppSpacing.spaceXs,
            ),
            itemCount: tiles.length,
            itemBuilder: (context, i) {
              final key = tiles[i];
              return Center(
                child: _IconTile(
                  key: categoryIconTileKey(key),
                  entry: categoryIcons[key]!,
                  family: categoryIconFamilyOf(key),
                  kind: widget.kind,
                  selected: key == widget.current,
                  onTap: () => _choose(key),
                ),
              );
            },
          ),
        );
    }
    if (slivers.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceMd),
          child: Text(
            l10n.categoryIconPickerEmpty,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return SliverMainAxisGroup(slivers: slivers);
  }
}

/// The border and check badge of a chosen tile.
Widget _selectable({
  required BuildContext context,
  required bool selected,
  required Widget child,
}) {
  final colors = context.appColors;
  return Stack(
    clipBehavior: Clip.none,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
          border: Border.all(
            color: selected ? colors.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: child,
      ),
      if (selected)
        PositionedDirectional(
          end: -4,
          top: -4,
          child: ExcludeSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Symbols.check_rounded,
                size: 14,
                color: colors.onPrimary,
              ),
            ),
          ),
        ),
    ],
  );
}

class _IconTile extends ConsumerWidget {
  const new({
    super.key,
    required this.entry,
    required this.family,
    required this.kind,
    required this.selected,
    required this.onTap,
  });

  final CategoryIconEntry entry;
  final CategoryIconFamily? family;
  final TransactionKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    // The tile shows the colour the icon will have: the user's style, on the
    // sheet instead of a circle.
    final paint = categoryIconPaint(
      style: ref.watch(categoryIconStyleProvider),
      kind: kind,
      family: family,
      colors: colors,
      dark: Theme.brightnessOf(context) == Brightness.dark,
    );
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return Semantics(
      button: true,
      selected: selected,
      label: categoryIconName(context, entry),
      excludeSemantics: true,
      onTap: onTap,
      child: _selectable(
        context: context,
        selected: selected,
        child: SizedBox(
          width: categoryIconTileSize - 4,
          height: categoryIconTileSize - 4,
          child: Material(
            type: MaterialType.transparency,
            child: FocusRing(
              borderRadius: radius,
              child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: Center(
                  child: DuotoneIcon(
                    entry.glyph,
                    size: categoryGlyphSize,
                    color: paint.glyph,
                    secondaryColor: paint.glyph,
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

class _NoIconTile extends StatelessWidget {
  const new({super.key, required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return Semantics(
      button: true,
      selected: selected,
      label: l10n.categoryIconNone,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: categoryIconTileSize,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.categoryIconNone,
                      style: AppTypography.bodyLg.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(Symbols.check_rounded, color: colors.primary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
