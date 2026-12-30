import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/household/private_fund_targets.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_sections.dart';
import 'package:our_money/presentation/accounts/account_type_labels.dart';
import 'package:our_money/presentation/accounts/accounts_providers.dart'
    show accountBalancesProvider, accountLayoutProvider;
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// The widest a picker sheet gets on an expanded window (DESIGN
/// `record-form-panel` `dialogMaxWidth`).
const double pickerSheetMaxWidth = 560;

/// Minimum height of a row of a picker sheet (DESIGN `picker-sheet`
/// `rowMinHeight`).
const double pickerRowMinHeight = 56;

/// How many category tiles a row of the category picker has (DESIGN
/// `picker-sheet` `categoryTileColumns`).
const int categoryTileColumns = 4;

/// Minimum height of a category tile (DESIGN `picker-sheet`
/// `categoryTileMinHeight`).
const double categoryTileMinHeight = 72;

/// Size of the round icon of a category tile (DESIGN `picker-sheet`
/// `categoryIconSize`).
const double categoryTileIconSize = categoryIconSize;

/// The text scale from which the category picker lists the parents in rows
/// instead of the grid.
const double categoryGridMaxTextScale = 1.5;

/// The share of the window height the category picker has at least when it
/// opens on a compact or medium window (Story 4.17).
const double categorySheetInitialHeightFraction = 0.6;

/// A picker sheet lists its items lazily (a sliver list) from this many
/// items; a shorter one keeps a plain column that is as tall as it is.
const int pickerLazyMinCount = 16;

/// The category picker has a search field when it offers more categories
/// than this (parents and subcategories together).
const int categorySearchMinCount = 12;

/// What the account picker returns when the owner chooses "Tạo Tài khoản
/// tiền" in its empty state.
const String createAccountChoice = '_create_account';

const String _memberFundPrefix = '_member_fund:';

/// What the account picker returns when the user chooses the private funds
/// of the member of membership [membershipId] (Story 6.3); [memberFundOf]
/// reads it back.
String memberFundChoice(String membershipId) =>
    '$_memberFundPrefix$membershipId';

/// The membership of a choice of [memberFundChoice], or `null` when
/// [choice] is not one.
String? memberFundOf(String? choice) =>
    choice != null && choice.startsWith(_memberFundPrefix)
    ? choice.substring(_memberFundPrefix.length)
    : null;

/// The constraints of a picker sheet in [context]: at most
/// [pickerSheetMaxWidth] wide on an expanded window, none otherwise.
BoxConstraints? pickerSheetConstraintsOf(BuildContext context) =>
    windowClassOf(context) == WindowClass.expanded
    ? const BoxConstraints(maxWidth: pickerSheetMaxWidth)
    : null;

/// The content of a DESIGN `picker-sheet`: the [title] (`headline-sm`, a
/// heading) with [action] (by default "Đóng") at the top, then [child],
/// which scrolls. The sheet's own frame comes from the theme's
/// `bottomSheetTheme`.
class PickerSheetFrame extends StatelessWidget {
  /// Creates the content.
  const new({
    super.key,
    required this.title,
    this.child,
    this.itemCount,
    this.itemBuilder,
    this.slivers,
    this.action,
    this.extraActions = const [],
    this.header,
    this.scrollController,
    this.fill = false,
  }) : assert(
         (child != null ? 1 : 0) +
                 (itemCount != null && itemBuilder != null ? 1 : 0) +
                 (slivers != null ? 1 : 0) ==
             1,
         'Give one of child, itemCount with itemBuilder, or slivers',
       );

  /// The content as slivers of one scroll view (always lazy), instead of
  /// [child] or [itemBuilder].
  final List<Widget>? slivers;

  /// The number of items when the content is a list given by [itemBuilder]
  /// instead of [child]: from [pickerLazyMinCount] they are built lazily as
  /// they scroll into view, fewer are laid out as a column.
  final int? itemCount;

  /// Builds item `index` of the list of [itemCount] items.
  final IndexedWidgetBuilder? itemBuilder;

  /// A widget between the title and the scrolling content (a search field),
  /// or `null`.
  final Widget? header;

  /// The controller of the scrolling content, or `null` for its own; a
  /// [DraggableScrollableSheet] passes its own so a drag up grows the sheet.
  final ScrollController? scrollController;

  /// Whether the content fills the height the sheet is given instead of
  /// being as tall as it is.
  final bool fill;

  /// The title.
  final String title;

  /// The button after the title, or `null` for "Đóng".
  final Widget? action;

  /// Buttons between the title and [action] (or "Đóng"), none by default.
  final List<Widget> extraActions;

  /// The content under the title, or `null` when [itemBuilder] gives a list.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final count = itemCount;
    final builder = itemBuilder;
    final lazy = count != null && count >= pickerLazyMinCount;
    final Widget scrolling;
    if (slivers != null) {
      scrolling = CustomScrollView(
        controller: scrollController,
        slivers: slivers!,
      );
    } else if (lazy && builder != null) {
      scrolling = CustomScrollView(
        controller: scrollController,
        slivers: [SliverList.builder(itemCount: count, itemBuilder: builder)],
      );
    } else {
      scrolling = SingleChildScrollView(
        controller: scrollController,
        child:
            child ??
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < (count ?? 0); i++) builder!(context, i),
              ],
            ),
      );
    }
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.margin,
          0,
          AppSpacing.margin,
          AppSpacing.spaceLg,
        ),
        child: Column(
          mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: AppTypography.headlineSm.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                ...extraActions,
                action ??
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.commonClose),
                    ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            if (header != null) ...[
              header!,
              const SizedBox(height: AppSpacing.spaceSm),
            ],
            if (fill)
              Expanded(child: scrolling)
            else
              Flexible(child: scrolling),
          ],
        ),
      ),
    );
  }
}

/// One row of a picker sheet, at least [pickerRowMinHeight] tall: an
/// optional [leading], the [title] (`body-lg`, bold when [selected]) over
/// an optional [subtitle] (`body-sm`, `on-surface-variant`), an optional
/// [trailing], and a `primary` check when [selected] (never colour alone).
/// One button for screen readers, with its selected state.
///
/// A row that is not [enabled] still shows, its title and [trailing] in the
/// disabled colour, but a tap does nothing and screen readers read it as a
/// disabled button; its [subtitle] should say why.
///
/// A [badge] (such as the `private-fund-badge`) shows under the title in
/// place of the [subtitle]; [textSemanticsLabel] then replaces the title and
/// the badge for screen readers, the rest of the row still read.
class PickerRow extends StatelessWidget {
  /// Creates a row.
  const new({
    super.key,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.badge,
    this.textSemanticsLabel,
    this.leading,
    this.trailing,
    this.selected = false,
    this.semanticsLabel,
    this.enabled = true,
  });

  /// A widget under the title in place of [subtitle], or `null`.
  final Widget? badge;

  /// The screen reader label of the title and its [subtitle] or [badge],
  /// or `null` to read them as they are.
  final String? textSemanticsLabel;

  /// The main text.
  final String title;

  /// The line under it, or `null`.
  final String? subtitle;

  /// A widget before the text, or `null`.
  final Widget? leading;

  /// A widget after the text, before the check, or `null`.
  final Widget? trailing;

  /// Whether this is the chosen value.
  final bool selected;

  /// What a tap does.
  final VoidCallback onTap;

  /// The screen reader label instead of the texts, or `null`.
  final String? semanticsLabel;

  /// Whether a tap chooses the row.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final subtitle = this.subtitle;
    final badge = this.badge;
    final textLabel = textSemanticsLabel;
    final leading = this.leading;
    final trailing = this.trailing;
    final onTap = enabled ? this.onTap : null;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final row = Material(
      type: MaterialType.transparency,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: pickerRowMinHeight),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceSm),
              child: Row(
                children: [
                  if (leading != null) ...[
                    leading,
                    const SizedBox(width: AppSpacing.spaceMd),
                  ],
                  Expanded(
                    child: Semantics(
                      label: textLabel,
                      excludeSemantics: textLabel != null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AppTypography.bodyLg.copyWith(
                              color: enabled
                                  ? colors.onSurface
                                  : colors.onSurface.withValues(
                                      alpha: disabledOpacity,
                                    ),
                              fontWeight: selected ? FontWeight.w700 : null,
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(height: AppSpacing.space2xs),
                            badge,
                          ] else if (subtitle != null)
                            Text(
                              subtitle,
                              style: AppTypography.bodySm.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: AppSpacing.spaceSm),
                    if (enabled)
                      trailing
                    else
                      Opacity(opacity: disabledOpacity, child: trailing),
                  ],
                  if (selected) ...[
                    const SizedBox(width: AppSpacing.spaceSm),
                    ExcludeSemantics(
                      child: Icon(Symbols.check_rounded, color: colors.primary),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final label = semanticsLabel;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: selected,
        label: label,
        excludeSemantics: label != null,
        onTap: label != null ? onTap : null,
        child: row,
      ),
    );
  }
}

/// Opens the category picker over the whole app: the categories of [kind]
/// a new transaction may take ([pickableCategories]), with the
/// subcategories when [subcategoriesEnabled]. Returns the chosen category,
/// or `null` when it is closed.
///
/// With nothing to choose, its empty state offers the owner
/// ([canManage]) "Mở Danh mục", which closes it and runs [onOpenCategories].
///
/// With [onEditCategories] (and [canManage]) the title row has the button
/// "Sửa Danh mục", which closes the picker and runs it; without it there is
/// no button.
Future<String?> showCategoryPicker(
  BuildContext context, {
  required LedgerSnapshot snapshot,
  required CategoryKind kind,
  required bool subcategoriesEnabled,
  required bool canManage,
  required VoidCallback onOpenCategories,
  VoidCallback? onEditCategories,
  String? selectedId,
}) => showAppModalBottomSheet<String>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: pickerSheetConstraintsOf(context),
  builder: (sheetContext) {
    Widget sheet(ScrollController? controller) => CategoryPickerSheet(
      entries: pickableCategories(
        snapshot,
        kind,
        subcategoriesEnabled: subcategoriesEnabled,
      ),
      kind: kind,
      canManage: canManage,
      selectedId: selectedId,
      onOpenCategories: onOpenCategories,
      onEditCategories: onEditCategories,
      scrollController: controller,
    );
    // Compact and medium windows: at least 60% of the height at first,
    // dragged up to the whole screen.
    if (windowClassOf(sheetContext) == WindowClass.expanded) return sheet(null);
    // The sheet lies below the status bar and has the drag handle above its
    // content: the share of what is left is worked out so that the whole sheet
    // is [categorySheetInitialHeightFraction] of the window. Read from the
    // view: inside the sheet the status bar is gone already.
    final window = MediaQuery.sizeOf(context).height;
    final top = MediaQueryData.fromView(View.of(context)).padding.top;
    final room = window - top - kMinInteractiveDimension;
    final fraction = room <= 0
        ? 1.0
        : ((window * categorySheetInitialHeightFraction -
                      kMinInteractiveDimension) /
                  room)
              .clamp(0.1, 1.0);
    return DraggableScrollableSheet(
      expand: false,
      snap: true,
      initialChildSize: fraction,
      minChildSize: fraction,
      builder: (_, controller) => sheet(controller),
    );
  },
);

/// Opens the category picker of a form (S11, S31, S32) with the owner's
/// button "Sửa Danh mục": a tap opens S30 on the segment of [kind], and on
/// return the picker opens again from the fresh ledger. When exactly one
/// category of [kind] a picker offers is new, [onAutoSelect] gets its ID and
/// it is the chosen one. Returns the chosen category, or `null` when the
/// picker is closed.
Future<String?> pickCategoryEditable(
  BuildContext context,
  WidgetRef ref, {
  required LedgerSnapshot snapshot,
  required CategoryKind kind,
  required bool subcategoriesEnabled,
  required bool canManage,
  required ValueChanged<String> onAutoSelect,
  String? selectedId,
}) async {
  final router = GoRouter.of(context);
  var current = snapshot;
  var selected = selectedId;
  String? autoSelected;
  Set<String> offered(LedgerSnapshot of) => {
    for (final entry in pickableCategories(
      of,
      kind,
      subcategoriesEnabled: subcategoriesEnabled,
    )) ...[entry.parent.id, for (final child in entry.children) child.id],
  };
  Set<String> known(LedgerSnapshot of) => {
    for (final category in of.categories)
      if (category.kind == kind) category.id,
  };
  while (true) {
    var edit = false;
    final id = await showCategoryPicker(
      context,
      snapshot: current,
      kind: kind,
      subcategoriesEnabled: subcategoriesEnabled,
      canManage: canManage,
      selectedId: selected,
      onOpenCategories: () =>
          unawaited(router.push<void>(AppRoutes.categories)),
      onEditCategories: canManage ? () => edit = true : null,
    );
    if (!edit || id != null || !context.mounted) return id ?? autoSelected;
    // Only an ID the ledger never had counts as new: not a category shown
    // again, nor one that synced in while the picker was open.
    final before = known(
      ref.read(ledgerStoreProvider)?.current.snapshot ?? current,
    );
    await router.push<void>(AppRoutes.categoriesOf(kind));
    if (!context.mounted) return null;
    final fresh = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (fresh == null) return autoSelected;
    current = fresh;
    final added = offered(fresh).difference(before);
    if (added.length == 1) {
      selected = autoSelected = added.single;
      onAutoSelect(added.single);
    }
  }
}

/// The category picker (DESIGN `picker-sheet`, categories): the parents in
/// a grid of [categoryTileColumns] (rows from [categoryGridMaxTextScale]);
/// a parent with no subcategory is chosen at once, one with subcategories
/// opens their list, with a row back, "Chỉ (parent)" (the parent alone) and
/// each subcategory.
class CategoryPickerSheet extends StatefulWidget {
  /// Creates the picker.
  const new({
    super.key,
    required this.entries,
    required this.kind,
    required this.canManage,
    required this.onOpenCategories,
    this.onEditCategories,
    this.selectedId,
    this.scrollController,
  });

  /// Closes the sheet and opens S30 for the owner's button "Sửa Danh mục",
  /// or `null` for no button.
  final VoidCallback? onEditCategories;

  /// The controller of the scrolling list when the sheet is a
  /// [DraggableScrollableSheet] (the sheet then fills its height), or `null`.
  final ScrollController? scrollController;

  /// What can be chosen ([pickableCategories]).
  final List<PickableCategory> entries;

  /// The kind of the categories, for the empty state.
  final CategoryKind kind;

  /// Whether the user manages the categories (the owner).
  final bool canManage;

  /// Opens S30, after the sheet closed.
  final VoidCallback onOpenCategories;

  /// The category chosen now, or `null`.
  final String? selectedId;

  @override
  State<CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<CategoryPickerSheet> {
  PickableCategory? _open;
  final TextEditingController _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// Whether the search field shows: more categories than
  /// [categorySearchMinCount], parents and subcategories together.
  bool get _searchable =>
      widget.entries.fold<int>(
        0,
        (count, entry) => count + 1 + entry.children.length,
      ) >
      categorySearchMinCount;

  /// The rows the query finds: a category whose name, or whose parent's
  /// name, holds it (without regard to case or diacritics).
  List<Widget> _searchRows(String needle) {
    bool matches(String name) => foldForSearch(name).text.contains(needle);
    final rows = <Widget>[];
    for (final entry in widget.entries) {
      final parentMatches = matches(entry.parent.name);
      if (parentMatches) {
        rows.add(
          PickerRow(
            key: ValueKey('category-picker-${entry.parent.id}'),
            leading: CategoryIcon(
              entry.parent.name,
              kind: transactionKindOfCategory(widget.kind),
              iconKey: entry.parent.icon,
            ),
            title: entry.parent.name,
            selected: widget.selectedId == entry.parent.id,
            onTap: () => _choose(entry.parent.id),
          ),
        );
      }
      for (final child in entry.children) {
        if (parentMatches || matches(child.name)) {
          rows.add(
            PickerRow(
              key: ValueKey('category-picker-${child.id}'),
              title: '${entry.parent.name} › ${child.name}',
              selected: widget.selectedId == child.id,
              onTap: () => _choose(child.id),
            ),
          );
        }
      }
    }
    return rows;
  }

  void _choose(String id) => Navigator.of(context).pop(id);

  void _tapParent(PickableCategory entry) {
    if (entry.children.isEmpty) {
      _choose(entry.parent.id);
    } else {
      setState(() => _open = entry);
    }
  }

  bool _isSelected(PickableCategory entry) {
    final selected = widget.selectedId;
    return selected != null &&
        (entry.parent.id == selected ||
            entry.children.any((child) => child.id == selected));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final open = _open;
    final needle = foldForSearch(_query.text.trim()).text;
    final showSearch = widget.entries.isNotEmpty && _searchable;
    final searching = showSearch && needle.isNotEmpty;
    Widget? content;
    var count = 0;
    IndexedWidgetBuilder? itemAt;
    if (widget.entries.isEmpty) {
      final isExpense = widget.kind == CategoryKind.expense;
      content = EmptyState(
        icon: AppDestination.categories.icon,
        title: isExpense
            ? l10n.recordNoCategoriesExpense
            : l10n.recordNoCategoriesIncome,
        body: widget.canManage
            ? l10n.recordNoCategoriesOwnerBody
            : l10n.recordNoCategoriesOthersBody,
        action: widget.canManage
            ? FilledButton(
                key: const ValueKey('category-picker-open-categories'),
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onOpenCategories();
                },
                child: Text(l10n.recordOpenCategories),
              )
            : null,
      );
    } else if (searching) {
      final rows = _searchRows(needle);
      if (rows.isEmpty) {
        content = Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceMd),
          child: Text(
            l10n.recordCategorySearchEmpty,
            key: const ValueKey('category-picker-search-empty'),
            style: AppTypography.bodyMd.copyWith(
              color: context.appColors.onSurfaceVariant,
            ),
          ),
        );
      } else {
        count = rows.length;
        itemAt = (_, i) => rows[i];
      }
    } else if (open != null) {
      final parent = open.parent;
      // Row back, divider, "Chỉ (parent)", then the subcategories.
      count = 3 + open.children.length;
      itemAt = (_, i) {
        if (i == 0) {
          return PickerRow(
            key: const ValueKey('category-picker-back'),
            leading: const Icon(Symbols.chevron_left_rounded),
            title: parent.name,
            semanticsLabel: l10n.recordCategoryBack(parent.name),
            onTap: () => setState(() => _open = null),
          );
        }
        if (i == 1) return const Divider(height: AppSpacing.spaceSm);
        if (i == 2) {
          return PickerRow(
            key: const ValueKey('category-picker-only'),
            title: l10n.recordCategoryOnly(parent.name),
            selected: widget.selectedId == parent.id,
            onTap: () => _choose(parent.id),
          );
        }
        final child = open.children[i - 3];
        return PickerRow(
          key: ValueKey('category-picker-${child.id}'),
          title: child.name,
          selected: widget.selectedId == child.id,
          onTap: () => _choose(child.id),
        );
      };
    } else if (MediaQuery.textScalerOf(context).scale(10) / 10 >=
        categoryGridMaxTextScale) {
      final entries = widget.entries;
      count = entries.length;
      itemAt = (_, i) {
        final entry = entries[i];
        return PickerRow(
          key: ValueKey('category-picker-${entry.parent.id}'),
          leading: CategoryIcon(
            entry.parent.name,
            kind: transactionKindOfCategory(widget.kind),
            iconKey: entry.parent.icon,
          ),
          title: entry.parent.name,
          selected: _isSelected(entry),
          trailing: entry.children.isEmpty
              ? null
              : const ExcludeSemantics(
                  child: Icon(Symbols.chevron_right_rounded),
                ),
          onTap: () => _tapParent(entry),
        );
      };
    } else {
      final entries = widget.entries;
      count = (entries.length + categoryTileColumns - 1) ~/ categoryTileColumns;
      itemAt = (_, row) {
        final start = row * categoryTileColumns;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = start; i < start + categoryTileColumns; i++)
              Expanded(
                child: i < entries.length
                    ? _CategoryTile(
                        key: ValueKey(
                          'category-picker-${entries[i].parent.id}',
                        ),
                        category: entries[i].parent,
                        selected: _isSelected(entries[i]),
                        hasChildren: entries[i].children.isNotEmpty,
                        onTap: () => _tapParent(entries[i]),
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        );
      };
    }
    final onEdit = widget.onEditCategories;
    return PickerSheetFrame(
      title: l10n.recordPickCategory,
      extraActions: [
        if (widget.canManage && onEdit != null)
          IconButton(
            key: const ValueKey('category-picker-edit'),
            icon: const Icon(Symbols.edit_rounded),
            tooltip: l10n.recordEditCategories,
            constraints: const BoxConstraints(
              minWidth: kMinInteractiveDimension,
              minHeight: kMinInteractiveDimension,
            ),
            onPressed: () {
              Navigator.of(context).pop();
              onEdit();
            },
          ),
      ],
      fill: widget.scrollController != null,
      scrollController: widget.scrollController,
      header: showSearch
          ? TextField(
              key: const ValueKey('category-picker-search'),
              controller: _query,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: l10n.recordCategorySearch,
                prefixIcon: const Icon(Symbols.search_rounded),
              ),
            )
          : null,
      itemCount: content == null ? count : null,
      itemBuilder: content == null ? itemAt : null,
      child: content,
    );
  }
}

/// A parent tile of the category grid: the round icon and the name (bold,
/// with a `primary` check badge, when chosen).
class _CategoryTile extends StatelessWidget {
  const new({
    super.key,
    required this.category,
    required this.selected,
    required this.hasChildren,
    required this.onTap,
  });

  final Category category;
  final bool selected;
  final bool hasChildren;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          type: MaterialType.transparency,
          child: FocusRing(
            borderRadius: radius,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: categoryTileMinHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceXs,
                    vertical: AppSpacing.spaceSm,
                  ),
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CategoryIcon(
                            category.name,
                            kind: transactionKindOfCategory(category.kind),
                            iconKey: category.icon,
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
                                    size: 16,
                                    color: colors.onPrimary,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.spaceXs),
                      Text(
                        category.name,
                        textAlign: TextAlign.center,
                        style: AppTypography.labelMd.copyWith(
                          color: colors.onSurface,
                          fontWeight: selected ? FontWeight.w700 : null,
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

/// Opens the account picker over the whole app: the accounts a new
/// transaction may use, grouped and ordered as on S24, each with its
/// balance. Returns the chosen account ID, [createAccountChoice] when the
/// owner ([canCreate]) chooses "Tạo Tài khoản tiền" in the empty state, or
/// `null` when it is closed.
///
/// [title] is the title of the sheet ("Chọn Tài khoản tiền" by default).
/// The account [disabledId] (the source, in the destination picker of a
/// transfer) shows but cannot be chosen, with [disabledReason] under it.
/// When [offers] is given, only the accounts it returns `true` for are
/// listed (S11 editing a transaction offers only the accounts that keep
/// its zone, Story 6.2). With [memberFunds] (the destination of a new
/// transfer, Story 6.3), a last group lists the private funds of those
/// members, chosen as [memberFundChoice]; [selectedMemberFund] is the one
/// chosen now.
Future<String?> showAccountPicker(
  BuildContext context, {
  required AppLanguage language,
  required bool canCreate,
  String? selectedId,
  String? title,
  String? disabledId,
  String? disabledReason,
  bool Function(Account)? offers,
  List<PrivateFundTarget> memberFunds = const [],
  String? selectedMemberFund,
}) => showAppModalBottomSheet<String>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: pickerSheetConstraintsOf(context),
  builder: (_) => AccountPickerSheet(
    language: language,
    canCreate: canCreate,
    selectedId: selectedId,
    title: title,
    disabledId: disabledId,
    disabledReason: disabledReason,
    offers: offers,
    memberFunds: memberFunds,
    selectedMemberFund: selectedMemberFund,
  ),
);

/// The account picker (DESIGN `picker-sheet`, accounts): the sections of
/// [accountLayout] without the hidden ones and without empty sections, a
/// group heading each, then one row per account: its name, its type line
/// and its balance (a debit card shows its linked account's). Funds are in
/// their group like any account.
///
/// When [offers] is given, the accounts it returns `false` for are left
/// out, and so is a section left with none; the empty state and the
/// sentence below count only what is listed.
///
/// The account [disabledId] shows, off, with [disabledReason] as its line
/// (the source of a transfer in its destination picker). When it is the
/// only account listed, a sentence under the list says a transfer needs
/// another one, and the owner ([canCreate]) gets "Tạo Tài khoản tiền".
///
/// When [memberFunds] is not empty, a last group "Tài khoản riêng của Thành
/// viên khác" (Story 6.3) has one row per member: a decorative lock, "Tài khoản
/// riêng của `tên`" over "Ẩn tên Quỹ và Số dư", never a balance; it returns
/// [memberFundChoice] of the member's membership.
class AccountPickerSheet extends ConsumerWidget {
  /// Creates the picker.
  const new({
    super.key,
    required this.language,
    required this.canCreate,
    this.selectedId,
    this.title,
    this.disabledId,
    this.disabledReason,
    this.offers,
    this.memberFunds = const [],
    this.selectedMemberFund,
  });

  /// The language of the amounts.
  final AppLanguage language;

  /// Whether the user creates accounts (the owner).
  final bool canCreate;

  /// The account chosen now, or `null`.
  final String? selectedId;

  /// The title, or `null` for "Chọn Tài khoản tiền".
  final String? title;

  /// The account that shows but cannot be chosen, or `null`.
  final String? disabledId;

  /// Why [disabledId] cannot be chosen.
  final String? disabledReason;

  /// Which accounts are listed, or `null` for all of them.
  final bool Function(Account)? offers;

  /// The other members whose private funds are listed last, or none.
  final List<PrivateFundTarget> memberFunds;

  /// The membership of the member fund chosen now, or `null`.
  final String? selectedMemberFund;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final offers = this.offers;
    // The layout and balances come from the providers S24 and Home share.
    final layout = ref.watch(accountLayoutProvider);
    // Each section with the entries it lists; a section with none is left
    // out.
    final sections = <({AccountSection section, List<AccountEntry> entries})>[];
    for (final section in layout?.sections ?? const <AccountSection>[]) {
      final entries = [
        for (final entry in section.entries)
          if (offers == null || offers(entry.account)) entry,
      ];
      if (entries.isNotEmpty) {
        sections.add((section: section, entries: entries));
      }
    }
    final balances = ref.watch(accountBalancesProvider).byAccountId;
    Money balanceOf(AccountEntry entry) {
      final linked = entry.linked;
      if (entry.account.type == AccountType.debitCard && linked != null) {
        return balances[linked.id] ?? Money(0, linked.currency);
      }
      return entry.balance;
    }

    Widget? content;
    // The items of the list, each built when it scrolls into view (a short
    // list is laid out as a column by the frame).
    final items = <Widget Function()>[];
    if (sections.isEmpty && memberFunds.isEmpty) {
      content = EmptyState(
        icon: AppDestination.accounts.icon,
        title: l10n.emptyMoneyAccountsTitle,
        body: canCreate
            ? l10n.homeNoMoneyAccountsOwnerBody
            : l10n.recordNoAccountsOthersBody,
        action: canCreate
            ? FilledButton(
                key: const ValueKey('account-picker-create'),
                onPressed: () => Navigator.of(context).pop(createAccountChoice),
                child: Text(l10n.homeCreateMoneyAccount),
              )
            : null,
      );
    } else {
      Widget heading(String text, {Key? key}) => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceSm,
          vertical: AppSpacing.spaceXs,
        ),
        child: Semantics(
          header: true,
          child: Text(
            text,
            key: key,
            style: AppTypography.labelMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
      for (final (index, (:section, :entries)) in sections.indexed) {
        items.add(
          () => Padding(
            padding: EdgeInsets.only(top: index > 0 ? AppSpacing.spaceSm : 0),
            child: heading(accountSectionTitle(l10n, section)),
          ),
        );
        for (final entry in entries) {
          items.add(
            () => PickerRow(
              key: ValueKey('account-picker-${entry.account.id}'),
              title: entry.account.name,
              subtitle: entry.account.id == disabledId
                  ? disabledReason ?? _typeLine(l10n, entry)
                  : _typeLine(l10n, entry),
              // A private fund of the user: the badge in place of the type
              // line (Story 6.1), unless the row says why it is off.
              badge:
                  showsPrivateFundBadge(entry.account) &&
                      entry.account.id != disabledId
                  ? const PrivateFundBadge()
                  : null,
              textSemanticsLabel:
                  showsPrivateFundBadge(entry.account) &&
                      entry.account.id != disabledId
                  ? privateFundOwnerLabel(l10n, entry.account)
                  : null,
              selected: entry.account.id == selectedId,
              enabled: entry.account.id != disabledId,
              trailing: MoneyText(
                balanceOf(entry),
                language: language,
                textAlign: TextAlign.end,
                style: AppTypography.bodySm,
              ),
              onTap: () => Navigator.of(context).pop(entry.account.id),
            ),
          );
        }
      }
      if (memberFunds.isNotEmpty) {
        items.add(
          () => Padding(
            padding: EdgeInsets.only(
              top: sections.isNotEmpty ? AppSpacing.spaceSm : 0,
            ),
            child: heading(
              l10n.recordMemberFundsSection,
              key: const ValueKey('account-picker-member-funds'),
            ),
          ),
        );
        for (final target in memberFunds) {
          items.add(() {
            final name = target.displayName ?? l10n.membersUnnamed;
            return PickerRow(
              key: ValueKey('account-picker-member-${target.membershipId}'),
              leading: ExcludeSemantics(
                child: Icon(
                  Symbols.lock_rounded,
                  color: colors.onSurfaceVariant,
                ),
              ),
              title: l10n.bookPrivateFundOf(name),
              subtitle: l10n.recordMemberFundSubtitle,
              semanticsLabel: l10n.recordMemberFundSpoken(name),
              selected: target.membershipId == selectedMemberFund,
              onTap: () =>
                  Navigator.of(context)
                      .pop(memberFundChoice(target.membershipId)),
            );
          });
        }
      }
      if (memberFunds.isEmpty &&
          sections.every(
            (listed) =>
                listed.entries.every((entry) => entry.account.id == disabledId),
          )) {
        items.add(
          () => Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceMd),
            child: Text(
              l10n.recordToNeedsAnother,
              key: const ValueKey('account-picker-needs-another'),
              textAlign: TextAlign.center,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        );
        if (canCreate) {
          items.add(
            () => Padding(
              padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
              child: Center(
                child: FilledButton(
                  key: const ValueKey('account-picker-create'),
                  onPressed: () =>
                      Navigator.of(context).pop(createAccountChoice),
                  child: Text(l10n.homeCreateMoneyAccount),
                ),
              ),
            ),
          );
        }
      }
    }
    return PickerSheetFrame(
      title: title ?? l10n.recordPickAccount,
      itemCount: content == null ? items.length : null,
      itemBuilder: content == null ? (_, i) => items[i]() : null,
      child: content,
    );
  }

  static String _typeLine(AppLocalizations l10n, AccountEntry entry) {
    final account = entry.account;
    final linkedName = entry.linked?.name;
    return account.type == AccountType.debitCard && linkedName != null
        ? l10n.accountDebitCardLine(linkedName)
        : accountTypeLabel(l10n, account.type);
  }
}
