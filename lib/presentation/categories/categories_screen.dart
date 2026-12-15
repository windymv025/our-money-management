import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_group_header.dart';
import 'package:our_money/presentation/categories/category_form_screen.dart'
    show categoryKindLabel;
import 'package:our_money/presentation/categories/delete_category_flow.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/reorder_row.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The content of S30, for `DestinationPage(body:)`.
Widget categoriesBody(BuildContext context, EdgeInsets padding) =>
    CategoriesBody(padding: padding);

/// The width kept for the menu button of a category row.
const double _menuWidth = 48;

/// Minimum height of a category row.
const double categoryRowMinHeight = 48;

/// S30, the categories of the household (FR-12), in two levels: "Chi" and
/// "Thu" tabs (expense first), each listing the shown top-level categories
/// with their shown subcategories indented under them ([categoryTree]),
/// then the collapsed "Đã ẩn (N)" section. While the household turned
/// subcategories off, a line says so.
///
/// The owner (manage_accounts_and_categories) also gets "Tạo Danh mục",
/// "Sắp xếp" (a mode with drag handles and Lên / Xuống buttons; a
/// subcategory moves only within its parent), "Thêm Danh mục con" on each
/// top-level category, rows that open the category form, and "Bỏ ẩn" on
/// hidden categories. Editors and viewers only read: no button, and a tap
/// on a row does nothing. Each row has a menu "Xoá" (Story 3.18; not for a
/// system category), which asks first when no transaction is filed under
/// the category and otherwise opens the delete screen.
///
/// A progress ring shows until the ledger has loaded; a kind with no live
/// category shows an empty state.
class CategoriesBody extends ConsumerStatefulWidget {
  /// Creates S30's content, keeping [padding] clear of the bars.
  const new({
    super.key,
    this.padding = EdgeInsets.zero,
    this.initialKind = CategoryKind.expense,
  });

  /// The segment shown first.
  final CategoryKind initialKind;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  ConsumerState<CategoriesBody> createState() => _CategoriesBodyState();
}

class _CategoriesBodyState extends ConsumerState<CategoriesBody> {
  late CategoryKind _kind = widget.initialKind;
  bool _reordering = false;

  @override
  void didUpdateWidget(CategoriesBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The route can be rebuilt with another `?kind=` while its state stays.
    if (oldWidget.initialKind != widget.initialKind) {
      _kind = widget.initialKind;
    }
  }

  /// Runs [action] with the category use cases and the ledger now, and
  /// shows the failure in a snackbar.
  Future<void> _run(
    Future<Result<void, Failure>> Function(
      CategoryUseCases useCases,
      LedgerSnapshot snapshot,
    )
    action,
  ) async {
    final useCases = ref.read(categoryUseCasesProvider);
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    final Result<void, Failure> result;
    if (useCases == null || snapshot == null) {
      result = const Err(NotFoundFailure());
    } else {
      result = await action(useCases, snapshot);
    }
    if (!mounted) return;
    if (result case Err(:final error)) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    }
  }

  void _openNew({String? parentId}) =>
      unawaited(context.push(AppRoutes.newCategory(_kind, parentId: parentId)));

  void _openEdit(Category category) =>
      unawaited(context.push(AppRoutes.editCategory(category.id)));

  void _delete(Category category) =>
      unawaited(startCategoryDelete(context, categoryId: category.id));

  void _unhide(Category category) => unawaited(
    _run(
      (useCases, snapshot) =>
          useCases.setHidden(snapshot, category.id, hidden: false),
    ),
  );

  void _reorder(String? parentId, List<String> ids) => unawaited(
    _run(
      (useCases, snapshot) => useCases.reorder(snapshot, _kind, parentId, ids),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final padding = widget.padding;
    final household = ref.watch(currentHouseholdProvider);
    final ledger = ref.watch(ledgerStateProvider);
    final state = ledger.value;
    if (household.isLoading ||
        ledger.isLoading ||
        (state != null && !state.loaded)) {
      return Padding(
        padding: padding,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final current = shownHouseholdOf(household);
    final canManage =
        current?.can(HouseholdPermission.manageAccountsAndCategories) ?? false;
    final subcategoriesEnabled = current?.subcategoriesEnabled ?? true;
    final tree = state == null
        ? const CategoryTree(active: [], hidden: [])
        : categoryTree(state.snapshot, _kind);
    if (_reordering && canManage && tree.active.isNotEmpty) {
      return _ReorderView(
        tree: tree,
        padding: padding,
        onDone: () => setState(() => _reordering = false),
        onReorder: _reorder,
      );
    }

    final header = <Widget>[
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: SegmentedControl<CategoryKind>(
          key: const ValueKey('categories-kind'),
          label: l10n.transactionDetailKind,
          keyPrefix: 'categories-kind',
          values: const [CategoryKind.expense, CategoryKind.income],
          selected: _kind,
          labelOf: (kind) => categoryKindLabel(l10n, kind),
          onSelected: (kind) => setState(() => _kind = kind),
        ),
      ),
      if (!subcategoriesEnabled)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
          child: Text(
            l10n.categoriesSubcategoriesOff,
            key: const ValueKey('categories-subcategories-off'),
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
    ];

    if (tree.isEmpty) {
      final isExpense = _kind == CategoryKind.expense;
      // The empty state sits under the tabs and scrolls with them.
      return SingleChildScrollView(
        padding: padding.copyWith(
          top: padding.top + AppSpacing.spaceSmMd,
          bottom: padding.bottom + AppSpacing.spaceXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...header,
            EmptyState(
              icon: AppDestination.categories.icon,
              title: isExpense
                  ? l10n.emptyCategoriesExpenseTitle
                  : l10n.emptyCategoriesIncomeTitle,
              body: !canManage
                  ? l10n.emptyCategoriesOthersBody
                  : isExpense
                  ? l10n.emptyCategoriesExpenseOwnerBody
                  : l10n.emptyCategoriesIncomeOwnerBody,
              action: canManage
                  ? FilledButton(
                      onPressed: _openNew,
                      child: Text(l10n.categoryCreate),
                    )
                  : null,
            ),
          ],
        ),
      );
    }

    final toggled = ref.watch(collapsedGroupsProvider);
    final language = ref.watch(appLanguageProvider);
    final hiddenKey = hiddenCategoriesKeyOf(_kind);
    final hiddenCollapsed = isSectionCollapsed(hiddenKey, toggled);
    VoidCallback? editOf(Category category) =>
        canManage ? () => _openEdit(category) : null;
    final householdId = current?.id;
    // The owner's menu of a row: "Xoá"; a system category has none.
    Widget? menuOf(Category category) =>
        canManage && canDeleteCategory(householdId, category)
        ? _CategoryMenu(category: category, onDelete: () => _delete(category))
        : null;

    // A subcategory reads as "Parent › Child" to screen readers, as it does
    // in a transaction; tapping it still opens the form.
    Widget childRow(Category parent, Category child) {
      final onTap = editOf(child);
      return Semantics(
        key: ValueKey('category-row-${child.id}'),
        label: '${parent.name}$categoryLabelSeparator${child.name}',
        button: onTap != null,
        onTap: onTap,
        excludeSemantics: true,
        child: CategoryRow(
          title: child.name,
          child: true,
          onTap: onTap,
          menu: menuOf(child),
        ),
      );
    }

    // The rows of each card, flattened: a parent, then its subcategories.
    final activeLines = <_Line>[
      for (final node in tree.active) ...[
        _Line(node.parent),
        for (final child in node.children) _Line(child, parent: node.parent),
      ],
    ];
    final hiddenLines = <_Line>[
      for (final entry in tree.hidden) ...[
        _Line(entry.category, hiddenParent: entry.parent, hidden: true),
        for (final child in entry.children)
          _Line(child, parent: entry.category),
      ],
    ];

    Widget rowOf(_Line line) {
      final parent = line.parent;
      if (parent != null) return childRow(parent, line.category);
      final category = line.category;
      final hiddenParent = line.hiddenParent;
      final hidden = line.hidden;
      return CategoryRow(
        key: ValueKey('category-row-${category.id}'),
        title: hiddenParent == null
            ? category.name
            : '${hiddenParent.name}$categoryLabelSeparator${category.name}',
        onTap: editOf(category),
        menu: menuOf(category),
        action: !canManage
            ? null
            : hidden
            ? TextButton(
                key: ValueKey('category-unhide-${category.id}'),
                onPressed: () => _unhide(category),
                child: Text(
                  l10n.accountUnhide,
                  semanticsLabel: l10n.categoryUnhideLabel(category.name),
                ),
              )
            : TextButton(
                key: ValueKey('category-add-child-${category.id}'),
                onPressed: () => _openNew(parentId: category.id),
                child: Text(
                  l10n.categoryAddChild,
                  semanticsLabel: l10n.categoryAddChildLabel(category.name),
                ),
              ),
      );
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: padding.copyWith(
            top: padding.top + AppSpacing.spaceSmMd,
            bottom: padding.bottom + AppSpacing.spaceXl,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...header,
                    if (canManage) ...[
                      const SizedBox(height: AppSpacing.spaceSm),
                      Wrap(
                        spacing: AppSpacing.spaceSm,
                        runSpacing: AppSpacing.spaceXs,
                        children: [
                          FilledButton.icon(
                            key: const ValueKey('categories-create'),
                            onPressed: _openNew,
                            icon: const Icon(Symbols.add_rounded),
                            label: Text(l10n.categoryCreate),
                          ),
                          if (tree.active.isNotEmpty)
                            TonalButton.icon(
                              key: const ValueKey('categories-reorder'),
                              onPressed: () =>
                                  setState(() => _reordering = true),
                              icon: const Icon(Symbols.swap_vert_rounded),
                              label: Text(l10n.moneyAccountsReorder),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.spaceSm),
                    if (tree.active.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.spaceXs,
                          vertical: AppSpacing.spaceSm,
                        ),
                        child: Text(
                          _kind == CategoryKind.expense
                              ? l10n.categoriesAllHiddenExpense
                              : l10n.categoriesAllHiddenIncome,
                          key: const ValueKey('categories-all-hidden'),
                          style: AppTypography.bodyMd.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (activeLines.isNotEmpty)
                GroupedListSliver(
                  rowCount: activeLines.length,
                  rowBuilder: (context, i) => rowOf(activeLines[i]),
                ),
              if (tree.hidden.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
                    child: AccountGroupHeader(
                      key: ValueKey('account-group-header-$hiddenKey'),
                      title: l10n.accountSectionHidden(tree.hidden.length),
                      language: language,
                      collapsed: hiddenCollapsed,
                      onToggle: () => ref
                          .read(collapsedGroupsProvider.notifier)
                          .toggle(hiddenKey),
                    ),
                  ),
                ),
                if (!hiddenCollapsed)
                  GroupedListSliver(
                    rowCount: hiddenLines.length,
                    rowBuilder: (context, i) => rowOf(hiddenLines[i]),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One row of a card of S30: a [category] with the [parent] it is a
/// subcategory of, or a top-level category (hidden ones may carry their
/// [hiddenParent], shown as "Parent › Child").
class _Line {
  const new(
    this.category, {
    this.parent,
    this.hiddenParent,
    this.hidden = false,
  });

  final Category category;
  final Category? parent;
  final Category? hiddenParent;

  /// Whether the row is in the "Đã ẩn" card, with "Bỏ ẩn".
  final bool hidden;
}

/// The owner's menu of a category row: "Xoá" (Story 3.18).
class _CategoryMenu extends StatelessWidget {
  const new({required this.category, required this.onDelete});

  final Category category;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<VoidCallback>(
      key: ValueKey('category-menu-${category.id}'),
      tooltip: l10n.categoryActions(category.name),
      icon: const Icon(Symbols.more_vert_rounded),
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        PopupMenuItem(
          key: ValueKey('category-menu-delete-${category.id}'),
          value: onDelete,
          child: Text(l10n.commonDelete),
        ),
      ],
    );
  }
}

/// One category in the S30 list: its [title] (`body-lg`), indented when it
/// is a subcategory ([child]), and [action] at the end. A tap calls
/// [onTap]; with no [onTap] the row is plain text.
class CategoryRow extends StatelessWidget {
  /// Creates the row.
  const new({
    super.key,
    required this.title,
    this.child = false,
    this.onTap,
    this.action,
    this.menu,
  });

  /// The category name, or "Parent › Child".
  final String title;

  /// Whether the row is a subcategory, indented under its parent.
  final bool child;

  /// Opens the category form, or `null`.
  final VoidCallback? onTap;

  /// A button after the name (outside the row's button), or `null`.
  final Widget? action;

  /// The owner's menu button at the very end of the row, or `null`.
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final onTap = this.onTap;
    final action = this.action;
    final menu = this.menu;
    final text = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: categoryRowMinHeight),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: child ? AppSpacing.spaceXl : AppSpacing.spaceMd,
          end: AppSpacing.spaceXs,
          top: AppSpacing.spaceSm,
          bottom: AppSpacing.spaceSm,
        ),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            title,
            style: (child ? AppTypography.bodyMd : AppTypography.bodyLg)
                .copyWith(color: colors.onSurface),
          ),
        ),
      ),
    );
    final row = onTap == null
        ? text
        : MergeSemantics(
            child: Semantics(
              button: true,
              child: Material(
                type: MaterialType.transparency,
                child: FocusRing(
                  borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadius.base),
                  ),
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppRadius.base),
                    ),
                    child: text,
                  ),
                ),
              ),
            ),
          );
    if (action == null && menu == null) return row;
    // The button takes at most half the width (less the menu button); its
    // text wraps beyond that.
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          Expanded(child: row),
          if (action != null)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    (constraints.maxWidth - (menu == null ? 0 : _menuWidth)) /
                    2,
              ),
              child: action,
            ),
          ?menu,
        ],
      ),
    );
  }
}

/// The reorder mode of S30: each shown top-level category of the kind with
/// a drag handle and Lên / Xuống, each with its shown subcategories (handle,
/// Lên / Xuống, only within that parent). "Xong" leaves the mode. Each move
/// writes only the categories whose `sort_order` changes.
class _ReorderView extends StatelessWidget {
  const new({
    required this.tree,
    required this.padding,
    required this.onDone,
    required this.onReorder,
  });

  final CategoryTree tree;
  final EdgeInsets padding;
  final VoidCallback onDone;
  final void Function(String? parentId, List<String> orderedIds) onReorder;

  void _move(String? parentId, List<Category> items, int from, int to) {
    final ids = [for (final item in items) item.id];
    if (to < 0 || to >= ids.length || from == to) return;
    ids.insert(to, ids.removeAt(from));
    onReorder(parentId, ids);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final parents = [for (final node in tree.active) node.parent];
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: tree.active.length,
      padding: padding.copyWith(
        top: padding.top + AppSpacing.spaceSmMd,
        bottom: padding.bottom + AppSpacing.spaceXl,
      ),
      header: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  l10n.moneyAccountsReorder,
                  style: AppTypography.labelLg.copyWith(
                    color: context.appColors.onSurface,
                  ),
                ),
              ),
            ),
            FilledButton(
              key: const ValueKey('categories-reorder-done'),
              onPressed: onDone,
              child: Text(l10n.moneyAccountsReorderDone),
            ),
          ],
        ),
      ),
      onReorderItem: (from, to) => _move(null, parents, from, to),
      itemBuilder: (context, index) {
        final node = tree.active[index];
        return Column(
          key: ValueKey('reorder-category-${node.parent.id}'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReorderRow(
              index: index,
              count: parents.length,
              title: node.parent.name,
              heading: true,
              onMove: (from, to) => _move(null, parents, from, to),
            ),
            if (node.children.isNotEmpty)
              // The subcategories of one parent: a short list of its own.
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorderItem: (from, to) =>
                    _move(node.parent.id, node.children, from, to),
                children: [
                  for (final (childIndex, child) in node.children.indexed)
                    Padding(
                      key: ValueKey('reorder-category-${child.id}'),
                      padding: const EdgeInsetsDirectional.only(
                        start: AppSpacing.spaceMd,
                      ),
                      child: ReorderRow(
                        index: childIndex,
                        count: node.children.length,
                        title: child.name,
                        onMove: (from, to) =>
                            _move(node.parent.id, node.children, from, to),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
