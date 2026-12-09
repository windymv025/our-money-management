import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_filter_bar.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_view_switcher.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/keyboard_hub.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// The text scale from which the second row of the compact header breaks:
/// the range on one line, the search and filter buttons on the next.
const double bookToolbarBreakScale = 1.3;

/// DESIGN `book-toolbar`: the header of the book (Story 4.14), built for
/// [view] with the [summary] (the strip of totals, or the account card of
/// S14) as its last row.
///
/// Compact and medium windows: row 1 the [BookViewSwitcher]; row 2 the
/// [BookPeriodSelector] and, when the view is [filterable] (the day list),
/// the search button (🔍, "Tìm Giao dịch") and the filter button ("Bộ lọc",
/// with a badge counting the conditions on) that opens the filter sheet
/// ([BookFilterListSheet]); the search field in one row of its own once 🔍
/// is tapped (focused, with "Đóng tìm", which, like Back, closes it and drops
/// the words; it stays open while it has words, also across views); a row of
/// [BookFilterChips] for the conditions that are on; then the [summary].
///
/// Expanded windows (S14): one row with the selector, the search field
/// ([BookToolbarTokens.searchFieldWidthExpanded] wide, always there) and the
/// button "Bộ lọc (n)" that opens a popover of the same rows; the chips, then
/// the [summary] under it.
///
/// Screen readers hear "N Giao dịch khớp" once the results stay the same.
class BookToolbar extends ConsumerStatefulWidget {
  /// Creates the header of [view].
  const new({
    super.key,
    required this.view,
    required this.filterable,
    this.summary,
  });

  /// The book shown.
  final BookView view;

  /// Whether the view is searched and filtered (the day list, S14).
  final bool filterable;

  /// The last row: the totals.
  final Widget? summary;

  @override
  ConsumerState<BookToolbar> createState() => _BookToolbarState();
}

class _BookToolbarState extends ConsumerState<BookToolbar> {
  final FocusNode _searchButton = FocusNode(debugLabel: 'book-search-button');
  final FocusNode _filterButton = FocusNode(debugLabel: 'book-filter-button');
  bool _searchOpen = false;
  bool _autofocus = false;
  late final KeyboardHub _hub = ref.read(keyboardHubProvider);

  @override
  void initState() {
    super.initState();
    _hub.registerOpenSearch(_openSearchByKey);
  }

  /// `/` where the search field is not always there: opens it (compact and
  /// medium windows, in the views that can be searched).
  bool _openSearchByKey() {
    // The book stays built under another tab: `/` is not for it then.
    if (!mounted ||
        !TickerMode.valuesOf(context).enabled ||
        !widget.filterable ||
        windowClassOf(context) == WindowClass.expanded) {
      return false;
    }
    _openSearch();
    return true;
  }

  @override
  void dispose() {
    _hub.unregisterOpenSearch(_openSearchByKey);
    _searchButton.dispose();
    _filterButton.dispose();
    super.dispose();
  }

  void _openSearch() => setState(() {
    _searchOpen = true;
    _autofocus = true;
  });

  void _closeSearch() {
    ref.read(bookFilterProvider.notifier).setQuery('');
    setState(() {
      _searchOpen = false;
      _autofocus = false;
    });
    _searchButton.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final filter = view.filter;
    final expanded = windowClassOf(context) == WindowClass.expanded;
    final filterable = widget.filterable;
    final searching =
        filterable && !expanded && (_searchOpen || filter.hasQuery);
    final summary = widget.summary;
    const gap = SizedBox(height: AppSpacing.spaceSm);
    final chips = filterable && bookFilterCount(filter) > 0
        ? BookFilterChips(key: const ValueKey('book-filter-bar'), view: view)
        : null;
    final Widget content;
    if (expanded) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.spaceSm,
            runSpacing: AppSpacing.spaceSm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (view.mode != BookViewMode.notes)
                SizedBox(
                  width: _expandedSelectorWidth,
                  child: BookPeriodSelector(view: view),
                ),
              if (filterable) ...[
                const SizedBox(
                  width: BookToolbarTokens.searchFieldWidthExpanded,
                  child: BookSearchField(),
                ),
                BookFilterButton(
                  key: const ValueKey('book-filter-button'),
                  view: view,
                  expanded: true,
                  focusNode: _filterButton,
                ),
              ],
              TextButton(
                key: const ValueKey('book-notes-toggle'),
                onPressed: () => ref
                    .read(bookSelectionProvider.notifier)
                    .selectMode(
                      view.mode == BookViewMode.notes
                          ? BookViewMode.day
                          : BookViewMode.notes,
                    ),
                child: Text(
                  bookViewModeLabel(
                    AppLocalizations.of(context),
                    view.mode == BookViewMode.notes
                        ? BookViewMode.day
                        : BookViewMode.notes,
                  ),
                ),
              ),
            ],
          ),
          ?_gapped(chips),
          ?_gapped(summary),
        ],
      );
    } else {
      final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
      // The notes are not limited to a range: no selector in their view.
      final selector = view.mode == BookViewMode.notes
          ? const SizedBox.shrink()
          : BookPeriodSelector(view: view, dense: true);
      final buttons = filterable
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ToolbarIconButton(
                  key: const ValueKey('book-search-button'),
                  focusNode: _searchButton,
                  label: AppLocalizations.of(context).bookSearchOpen,
                  icon: Symbols.search_rounded,
                  onPressed: _openSearch,
                ),
                BookFilterButton(
                  key: const ValueKey('book-filter-button'),
                  view: view,
                  expanded: false,
                  focusNode: _filterButton,
                ),
              ],
            )
          : null;
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BookViewSwitcher(
            selected: view.mode,
            onSelected: ref.read(bookSelectionProvider.notifier).selectMode,
          ),
          gap,
          if (buttons == null)
            selector
          else if (scale >= bookToolbarBreakScale)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                selector,
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: buttons,
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(child: selector),
                buttons,
              ],
            ),
          if (searching) ...[
            gap,
            BookSearchField(autofocus: _autofocus, onClose: _closeSearch),
          ],
          ?_gapped(chips),
          ?_gapped(summary),
        ],
      );
    }
    return BookMatchAnnouncer(
      filter: filter,
      count: view.results == null ? null : view.resultCount,
      child: PopScope(
        // Back closes the search before it leaves the book.
        canPop: !searching,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _closeSearch();
        },
        child: content,
      ),
    );
  }

  static const double _expandedSelectorWidth = 400;

  static Widget? _gapped(Widget? child) => child == null
      ? null
      : Padding(
          padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
          child: child,
        );
}

/// The filter button of the book header: on compact and medium windows the
/// icon `filter_list` with a badge counting the conditions on, read "Bộ
/// lọc, đang lọc 2 điều kiện", which opens the sheet [BookFilterListSheet];
/// when [expanded] the `button-secondary` "Bộ lọc (n)" that opens a popover
/// with the same rows, ↑ and ↓ between them, Enter opening the field's menu,
/// Escape closing the popover and giving the focus back to the button.
class BookFilterButton extends ConsumerStatefulWidget {
  /// Creates the button of [view].
  const new({
    super.key,
    required this.view,
    required this.expanded,
    required this.focusNode,
  });

  /// The book shown.
  final BookView view;

  /// Whether it is the button of an expanded window.
  final bool expanded;

  /// The node that gets the focus back once the sheet or popover closes.
  final FocusNode focusNode;

  @override
  ConsumerState<BookFilterButton> createState() => _BookFilterButtonState();
}

class _BookFilterButtonState extends ConsumerState<BookFilterButton> {
  final FocusNode _firstRow = FocusNode(debugLabel: 'book-filter-first-row');

  BookView get view => widget.view;
  FocusNode get focusNode => widget.focusNode;

  @override
  void dispose() {
    _firstRow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final count = bookFilterCount(view.filter);
    final expanded = widget.expanded;
    if (!expanded) {
      final label = count == 0
          ? l10n.bookFilterButton
          : l10n.bookFilterButtonActive(count);
      return Stack(
        alignment: Alignment.center,
        children: [
          _ToolbarIconButton(
            focusNode: focusNode,
            label: label,
            icon: Symbols.filter_list_rounded,
            onPressed: () => unawaited(_openSheet(context)),
          ),
          if (count > 0)
            PositionedDirectional(
              top: 6,
              end: 4,
              child: ExcludeSemantics(
                child: IgnorePointer(child: _Badge(count: count)),
              ),
            ),
        ],
      );
    }
    final labels = bookLabelsOf(ref, context);
    final notifier = ref.read(bookFilterProvider.notifier);
    return MenuAnchor(
      childFocusNode: focusNode,
      menuChildren: [
        for (final row in BookFilterRow.values)
          MenuItemButton(
            key: ValueKey('book-filter-row-${row.name}'),
            focusNode: row == BookFilterRow.values.first ? _firstRow : null,
            onPressed: () => unawaited(
              BookFilterPicker(
                context: context,
                notifier: notifier,
                labels: labels,
                view: view,
                returnFocus: (_) => focusNode,
              ).openRow(row),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 280),
              child: _RowText(
                name: bookFilterRowName(l10n, row),
                value: bookFilterValue(
                  row.field,
                  view.filter,
                  labels,
                  view,
                  scope: row.scope,
                ),
                active: _rowActive(row, view.filter, labels),
              ),
            ),
          ),
      ],
      builder: (context, controller, _) => OutlinedButton.icon(
        focusNode: focusNode,
        onPressed: () {
          if (controller.isOpen) {
            controller.close();
            return;
          }
          controller.open();
          // The first row has the focus, so ↑ and ↓ move between the rows.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && controller.isOpen) _firstRow.requestFocus();
          });
        },
        icon: const Icon(Symbols.filter_list_rounded),
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size(0, AppSpacing.minTouchTarget),
        ),
        label: Text(
          count == 0
              ? l10n.bookFilterButton
              : l10n.bookFilterButtonCount(count),
        ),
      ),
    );
  }

  Future<void> _openSheet(BuildContext context) async {
    await showAppModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: pickerSheetConstraintsOf(context),
      builder: (_) => const BookFilterListSheet(),
    );
    if (context.mounted) focusNode.requestFocus();
  }
}

bool _rowActive(BookFilterRow row, BookFilter filter, BookLabels labels) {
  if (row.field != BookFilterField.accounts ||
      row.scope == BookAccountScope.all) {
    return filter.isSet(row.field);
  }
  final selection = bookAccountSelection(filter, labels.snapshot, row.scope);
  return selection.ids.isNotEmpty || selection.types.isNotEmpty;
}

/// An icon button of the header, [BookToolbarTokens.iconButtonSize] square,
/// with a tooltip and read as [label] (one button, whatever the tooltip).
class _ToolbarIconButton extends StatelessWidget {
  const new({
    super.key,
    required this.focusNode,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final FocusNode focusNode;
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onPressed,
    child: IconButton(
      focusNode: focusNode,
      tooltip: label,
      constraints: const BoxConstraints.tightFor(
        width: BookToolbarTokens.iconButtonSize,
        height: BookToolbarTokens.iconButtonSize,
      ),
      icon: Icon(icon),
      onPressed: onPressed,
    ),
  );
}

/// The count badge of the filter button: `label-sm` `on-primary` on
/// `primary`, round.
class _Badge extends StatelessWidget {
  const new({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      key: const ValueKey('book-filter-badge'),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Center(
            widthFactor: 1,
            child: Text(
              '$count',
              textScaler: TextScaler.noScaling,
              style: AppTypography.labelSm.copyWith(color: colors.onPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

/// "name  value" of a row: the name left, what it keeps right.
class _RowText extends StatelessWidget {
  const new({required this.name, required this.value, required this.active});

  final String name;
  final String value;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        Flexible(
          child: Text(
            name,
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(width: AppSpacing.spaceMd),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTypography.bodyMd.copyWith(
              color: active ? colors.primary : colors.onSurfaceVariant,
              fontWeight: active ? FontWeight.w700 : null,
            ),
          ),
        ),
      ],
    );
  }
}

/// The `bottom-sheet` "Bộ lọc" (Story 4.14): a row for each filter field in
/// the order of FR-25 (Loại · Danh mục · Tài khoản tiền · Quỹ · Người tạo ·
/// Tag, then "Khoảng thời gian"), each "name · what it keeps", which opens
/// the field's own menu ([BookFilterPicker]); a choice applies at once, the
/// results being the "and" of every condition. At the foot "Xoá bộ lọc"
/// (every condition, not the search words) and "Xong".
class BookFilterListSheet extends ConsumerWidget {
  /// Creates the sheet.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(bookViewProvider);
    if (view == null) return const SizedBox.shrink();
    final labels = bookLabelsOf(ref, context);
    final notifier = ref.read(bookFilterProvider.notifier);
    final picker = BookFilterPicker(
      context: context,
      notifier: notifier,
      labels: labels,
      view: view,
    );
    final colors = context.appColors;
    final filter = view.filter;
    return PickerSheetFrame(
      title: l10n.bookFilterButton,
      action: const SizedBox.shrink(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final row in BookFilterRow.values)
            _SheetRow(
              key: ValueKey('book-filter-row-${row.name}'),
              name: bookFilterRowName(l10n, row),
              value: bookFilterValue(
                row.field,
                filter,
                labels,
                view,
                scope: row.scope,
              ),
              active: _rowActive(row, filter, labels),
              onTap: () => unawaited(picker.openRow(row)),
            ),
          const SizedBox(height: AppSpacing.spaceSm),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.spaceSm,
            runSpacing: AppSpacing.spaceSm,
            children: [
              TextButton(
                key: const ValueKey('book-filter-sheet-clear'),
                style: TextButton.styleFrom(foregroundColor: colors.primary),
                onPressed: bookFilterCount(filter) == 0
                    ? null
                    : () => BookFilterField.values.forEach(notifier.clear),
                child: Text(l10n.bookFilterClearAll),
              ),
              FilledButton(
                key: const ValueKey('book-filter-sheet-done'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.bookFilterDone),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const new({
    super.key,
    required this.name,
    required this.value,
    required this.active,
    required this.onTap,
  });

  final String name;
  final String value;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return Semantics(
      button: true,
      label: l10n.bookFilterRowLabel(name, value),
      excludeSemantics: true,
      onTap: onTap,
      child: FocusRing(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget + 8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: _RowText(name: name, value: value, active: active),
                ),
                const SizedBox(width: AppSpacing.spaceXs),
                Icon(
                  Symbols.chevron_right_rounded,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lays out [toolbar] and the list under it: the toolbar stays pinned on
/// top while the list scrolls (a hairline `outline-variant` under it once
/// the list is scrolled), unless it is taller than
/// [BookToolbarTokens.maxPinnedShare] of the window (large text, a window
/// on its side): then it is the first thing of the list and scrolls with it.
///
/// [builder] builds the list. It gets the `header` to put at the top of the
/// list (what is above the first row: with a pinned toolbar only
/// `listHeader`, otherwise the toolbar and `listHeader`) and the padding of
/// the list. [padding] is what the shell keeps clear of the bars; the top is
/// where the toolbar starts.
class BookPinnedLayout extends StatefulWidget {
  /// Creates the layout.
  const new({
    super.key,
    required this.toolbar,
    required this.padding,
    required this.builder,
    this.listHeader,
  });

  /// The header that may stay pinned.
  final Widget toolbar;

  /// What stays at the top of the list when the toolbar is pinned.
  final Widget? listHeader;

  /// Space the shell keeps clear of the bars and the window edges.
  final EdgeInsets padding;

  /// Builds the list under [toolbar].
  final Widget Function(Widget header, EdgeInsets padding) builder;

  @override
  State<BookPinnedLayout> createState() => _BookPinnedLayoutState();
}

class _BookPinnedLayoutState extends State<BookPinnedLayout> {
  final GlobalKey _toolbarKey = GlobalKey(debugLabel: 'book-toolbar');
  final ValueNotifier<bool> _scrolled = ValueNotifier(false);
  bool _pinned = true;
  bool _measuring = false;

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  /// Pins the toolbar unless it is taller than its share of the window.
  void _measure() {
    _measuring = false;
    if (!mounted) return;
    final box = _toolbarKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final limit =
        MediaQuery.sizeOf(context).height * BookToolbarTokens.maxPinnedShare;
    final pinned = box.size.height <= limit;
    if (pinned != _pinned) setState(() => _pinned = pinned);
  }

  void _scheduleMeasure() {
    if (_measuring) return;
    _measuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
      _scrolled.value = notification.metrics.extentBefore > 0;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    _scheduleMeasure();
    final colors = context.appColors;
    final padding = widget.padding;
    final listHeader = widget.listHeader ?? const SizedBox.shrink();
    final toolbar = NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _scheduleMeasure();
        return false;
      },
      child: SizeChangedLayoutNotifier(
        child: KeyedSubtree(key: _toolbarKey, child: widget.toolbar),
      ),
    );
    if (!_pinned) {
      return widget.builder(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [toolbar, listHeader],
        ),
        padding.copyWith(
          top: padding.top + AppSpacing.spaceSmMd,
          bottom: padding.bottom + AppSpacing.spaceXl,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder(
          valueListenable: _scrolled,
          builder: (context, scrolled, child) => DecoratedBox(
            key: const ValueKey('book-toolbar'),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(
                bottom: BorderSide(
                  color: scrolled ? colors.outlineVariant : Colors.transparent,
                ),
              ),
            ),
            child: child,
          ),
          child: Padding(
            padding: EdgeInsets.only(
              left: padding.left,
              right: padding.right,
              top: padding.top,
            ),
            child: toolbar,
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: widget.builder(
              listHeader,
              padding.copyWith(
                top: 0,
                bottom: padding.bottom + AppSpacing.spaceXl,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
