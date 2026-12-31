import 'dart:async';

import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_page_providers.dart';
import 'package:our_money/presentation/book/book_filter_bar.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_selection.dart';
import 'package:our_money/presentation/book/book_view_switcher.dart';
import 'package:our_money/presentation/book/ledger_scope.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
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

/// The narrowest window whose title row has room for the search and filters of
/// the table beside its buttons.
const double ledgerTitleActionsMinWidth = 1280;

/// Whether the search and filters of an expanded window are in the title row
/// ([LedgerTitleActions]) and not in a row under it.
bool searchInTitleOf(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= ledgerTitleActionsMinWidth &&
    MediaQuery.textScalerOf(context).scale(10) / 10 < bookToolbarBreakScale;

/// DESIGN `book-toolbar`: the header of the book and of the details of an
/// account, for [view].
///
/// Compact and medium windows (the part [LedgerPinnedLayout] keeps on top):
/// the [BookPeriodSelector] and, when the view is [filterable] (the day
/// list), the search button (🔍, "Tìm Giao dịch") and the filter button ("Bộ
/// lọc", with a badge counting the conditions on) that opens the filter sheet
/// ([BookFilterListSheet]); the search field in one row of its own once 🔍
/// is tapped (focused, with "Đóng tìm", which, like Back, closes it and drops
/// the words; it stays open while it has words, also across views); a row of
/// [BookFilterChips] for the conditions that are on; then the [summary].
///
/// Expanded windows: the search field and the button "Bộ lọc (n)" that opens
/// a popover of the same rows, unless the title row has them
/// ([searchInTitleOf]); the chips, then the [summary]. The range and the
/// totals are in the card of the table ([LedgerSummaryBar]).
///
/// Screen readers hear "N Giao dịch khớp" once the results stay the same.
class BookToolbar extends ConsumerStatefulWidget {
  /// Creates the header of [view].
  const new({
    super.key,
    required this.view,
    required this.filterable,
    this.summary,
    this.showSelector = true,
  });

  /// Whether the range shows (not when every year is listed).
  final bool showSelector;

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
    ledgerFilterActions(ref, widget.view.accountId).setQuery('');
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
          if (!searchInTitleOf(context))
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceSm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (filterable) ...[
                  SizedBox(
                    width: BookToolbarTokens.searchFieldWidthExpanded,
                    child: BookSearchField(accountId: view.accountId),
                  ),
                  BookFilterButton(
                    key: const ValueKey('book-filter-button'),
                    view: view,
                    expanded: true,
                    focusNode: _filterButton,
                  ),
                ],
                if (view.accountId == null) const BookNotesToggle(),
              ],
            ),
          ?_gapped(chips),
          ?_gapped(summary),
        ],
      );
    } else {
      final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
      // The notes are not limited to a range: no selector in their view.
      final selector = view.mode == BookViewMode.notes || !widget.showSelector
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
            BookSearchField(
              accountId: view.accountId,
              autofocus: _autofocus,
              onClose: _closeSearch,
            ),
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

  static Widget? _gapped(Widget? child) => child == null
      ? null
      : Padding(
          padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
          child: child,
        );
}

/// The button of an expanded book that goes to the day notes and back to the
/// transactions (a compact one has them in its view switcher).
class BookNotesToggle extends ConsumerWidget {
  /// Creates the button.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(
      bookSelectionProvider.select((c) => c.mode == BookViewMode.notes),
    );
    final other = notes ? BookViewMode.day : BookViewMode.notes;
    return TextButton(
      key: const ValueKey('book-notes-toggle'),
      onPressed: () =>
          ref.read(bookSelectionProvider.notifier).selectMode(other),
      child: Text(bookViewModeLabel(AppLocalizations.of(context), other)),
    );
  }
}

/// The search field and the filters of the table in the title row of a wide
/// window ([searchInTitleOf]): of the details of account [accountId], or of
/// the book.
class LedgerTitleActions extends ConsumerStatefulWidget {
  /// Creates the search and filters.
  const new({super.key, this.accountId});

  /// The account shown; `null` for the book.
  final String? accountId;

  @override
  ConsumerState<LedgerTitleActions> createState() => _LedgerTitleActionsState();
}

class _LedgerTitleActionsState extends ConsumerState<LedgerTitleActions> {
  final FocusNode _filterButton = FocusNode(debugLabel: 'book-filter-button');

  @override
  void dispose() {
    _filterButton.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accountId = widget.accountId;
    if (windowClassOf(context) != WindowClass.expanded ||
        !searchInTitleOf(context)) {
      return const SizedBox.shrink();
    }
    final view = ref.watch(ledgerViewProvider(accountId));
    if (view == null || !view.loaded) return const SizedBox.shrink();
    // Only the days of an account are searched, not its months and years.
    if (accountId != null &&
        ref.watch(
          accountPageSelectionProvider(accountId)
              .select((choice) => choice.mode != AccountDetailMode.day),
        )) {
      return const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (accountId == null) ...[
          const BookNotesToggle(),
          const SizedBox(width: AppSpacing.spaceSm),
        ],
        SizedBox(
          width: BookToolbarTokens.searchFieldWidthTitle,
          child: BookSearchField(accountId: accountId),
        ),
        const SizedBox(width: AppSpacing.spaceSm),
        BookFilterButton(
          key: const ValueKey('book-filter-button'),
          view: view,
          expanded: true,
          focusNode: _filterButton,
        ),
      ],
    );
  }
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
    final notifier = ledgerFilterActions(ref, view.accountId);
    return MenuAnchor(
      childFocusNode: focusNode,
      menuChildren: [
        for (final row in bookFilterRowsOf(view))
          MenuItemButton(
            key: ValueKey('book-filter-row-${row.name}'),
            focusNode: row == bookFilterRowsOf(view).first ? _firstRow : null,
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
      builder: (context, controller, _) => TonalButton.icon(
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
      builder: (_) => BookFilterListSheet(accountId: view.accountId),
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
  const new({super.key, this.accountId});

  /// The account whose details are filtered; `null` for the book.
  final String? accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(ledgerViewProvider(accountId));
    if (view == null) return const SizedBox.shrink();
    final labels = bookLabelsOf(ref, context);
    final notifier = ledgerFilterActions(ref, accountId);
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
          for (final row in bookFilterRowsOf(view))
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

/// The totals of [view], as the header of the book and of an account show
/// them: in, out and "Số dư cuối kỳ"; those of its results ("N Giao dịch
/// khớp", with "Chọn tất cả kết quả") while it is searched or filtered.
class LedgerTotals extends ConsumerWidget {
  /// Creates the totals of [view], [results] when it is searched.
  const new({super.key, required this.view, this.results = true});

  /// The page shown.
  final BookView view;

  /// Whether the totals are those of the results when there are any (not in
  /// the views that are not searched).
  final bool results;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider);
    final account = view.accountId != null;
    if (!results || view.results == null) {
      return SummaryStrip(
        income: view.income,
        expense: view.expense,
        currency: view.currency,
        language: language,
        closingBalance: view.closingBalance,
        account: account,
        showRemaining: !account,
        showScope: false,
        flat: true,
      );
    }
    return SummaryStrip(
      key: const ValueKey('book-results'),
      income: view.resultIncome,
      expense: view.resultExpense,
      currency: view.currency,
      language: language,
      account: account,
      matchCount: view.resultCount,
      matchAction: ref.watch(canSelectRowsProvider)
          ? TextButton(
              key: const ValueKey('book-select-all-results'),
              onPressed: () => selectAllResults(ref, view),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              child: Text(
                AppLocalizations.of(context).bookSelectAllResults,
                maxLines: 1,
              ),
            )
          : null,
      showScope: false,
      flat: true,
    );
  }
}

/// The first row of the card of an expanded window: ‹ range › (unless every
/// year is listed) with the [totals] beside it, or under it when there is no
/// room or the text is large.
class LedgerSummaryBar extends StatelessWidget {
  /// Creates the row of [view].
  const new({
    super.key,
    required this.view,
    required this.totals,
    this.showSelector = true,
  });

  /// The page shown.
  final BookView view;

  /// The totals of the range.
  final Widget totals;

  /// Whether the range shows.
  final bool showSelector;

  static const double _selectorWidth = 272;
  static const double _sideBySideWidth = 800;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.spaceSm,
      vertical: AppSpacing.spaceSm,
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final selector = showSelector
            ? BookPeriodSelector(view: view, dense: true)
            : null;
        final large =
            MediaQuery.textScalerOf(context).scale(10) / 10 >=
            bookToolbarBreakScale;
        if (large || constraints.maxWidth < _sideBySideWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [?selector, totals],
          );
        }
        return Row(
          children: [
            if (selector != null) ...[
              SizedBox(width: _selectorWidth, child: selector),
              const SizedBox(width: AppSpacing.spaceLg),
            ],
            Expanded(child: totals),
          ],
        );
      },
    ),
  );
}

/// How near the edges of the window a sideways swipe may not start: that
/// movement is the browser's or the phone's way back.
const double ledgerSwipeEdge = 32;

/// How far a sideways swipe goes to change the range.
const double ledgerSwipeMinDistance = 64;

/// How fast (logical pixels per second) a shorter swipe changes it too.
const double ledgerSwipeMinVelocity = 700;

/// Lays out the book and the details of an account on compact and medium
/// windows, as the slivers [builder] puts at the top of its list: [lead] (the
/// view switcher), which scrolls away, then [toolbar] (the range and its
/// totals), which stays on top while the list scrolls, then [listHeader].
///
/// A [toolbar] taller than [BookToolbarTokens.maxPinnedShare] of the window
/// (large text, a window on its side) scrolls away with the rest.
///
/// With [onStep], a swipe to the left goes to the next range (1) and one to
/// the right to the range before (−1), unless it starts within
/// [ledgerSwipeEdge] of the edge of the window.
///
/// [padding] is what the shell keeps clear of the bars; the list starts under
/// the top one.
class LedgerPinnedLayout extends StatefulWidget {
  /// Creates the layout.
  const new({
    super.key,
    required this.toolbar,
    required this.padding,
    required this.builder,
    this.lead,
    this.listHeader,
    this.onStep,
  });

  /// What is above the toolbar and scrolls away.
  final Widget? lead;

  /// The header that may stay pinned.
  final Widget toolbar;

  /// What is between the toolbar and the first row.
  final Widget? listHeader;

  /// Space the shell keeps clear of the bars and the window edges.
  final EdgeInsets padding;

  /// Goes to the range after (1) or before (−1); `null` for no swipe.
  final ValueChanged<int>? onStep;

  /// Builds the list that starts with the given slivers and keeps the given
  /// padding.
  final Widget Function(List<Widget> headerSlivers, EdgeInsets padding) builder;

  @override
  State<LedgerPinnedLayout> createState() => _LedgerPinnedLayoutState();
}

class _LedgerPinnedLayoutState extends State<LedgerPinnedLayout> {
  final GlobalKey _toolbarKey = GlobalKey(debugLabel: 'book-toolbar');
  bool _pinned = true;
  bool _measuring = false;
  double? _swiped;
  double? _limit;

  /// Pins the toolbar unless it is taller than its share of the window.
  void _measure() {
    _measuring = false;
    if (!mounted) return;
    final box = _toolbarKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final limit =
        MediaQuery.sizeOf(context).height * BookToolbarTokens.maxPinnedShare;
    final pinned = box.size.height <= limit;
    // Taller by its own doing (the search field, the chips), not because the
    // window turned.
    final grew = limit == _limit;
    _limit = limit;
    if (pinned == _pinned) return;
    setState(() => _pinned = pinned);
    if (!pinned && grew) {
      // It is now at the top of the list, maybe scrolled past: the user was
      // just using it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final toolbar = _toolbarKey.currentContext;
        if (toolbar == null || !toolbar.mounted) return;
        Scrollable.ensureVisible(
          toolbar,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      });
    }
  }

  void _scheduleMeasure() {
    if (_measuring) return;
    _measuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _swipeStart(DragStartDetails details) {
    final x = details.globalPosition.dx;
    final inside =
        x >= ledgerSwipeEdge &&
        x <= MediaQuery.sizeOf(context).width - ledgerSwipeEdge;
    _swiped = inside ? 0 : null;
  }

  void _swipeUpdate(DragUpdateDetails details) {
    final swiped = _swiped;
    if (swiped != null) _swiped = swiped + details.delta.dx;
  }

  void _swipeEnd(DragEndDetails details) {
    final swiped = _swiped;
    _swiped = null;
    if (swiped == null || swiped == 0) return;
    final velocity = details.velocity.pixelsPerSecond.dx;
    final fast =
        velocity.abs() >= ledgerSwipeMinVelocity &&
        velocity.sign == swiped.sign;
    if (swiped.abs() < ledgerSwipeMinDistance && !fast) return;
    widget.onStep?.call(swiped < 0 ? 1 : -1);
  }

  @override
  Widget build(BuildContext context) {
    _scheduleMeasure();
    final colors = context.appColors;
    final padding = widget.padding;
    final sides = EdgeInsets.only(left: padding.left, right: padding.right);
    final lead = widget.lead;
    final listHeader = widget.listHeader;
    final toolbar = _FreshSemantics(
      key: _toolbarKey,
      child: NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          _scheduleMeasure();
          return false;
        },
        child: SizeChangedLayoutNotifier(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            child: Padding(
              padding: sides.copyWith(bottom: AppSpacing.spaceXs),
              child: widget.toolbar,
            ),
          ),
        ),
      ),
    );
    final onStep = widget.onStep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: colors.surfaceContainerLowest,
          child: SizedBox(height: padding.top),
        ),
        Expanded(
          child: GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragStart: onStep == null ? null : _swipeStart,
            onHorizontalDragUpdate: onStep == null ? null : _swipeUpdate,
            onHorizontalDragEnd: onStep == null ? null : _swipeEnd,
            child: widget.builder(
              [
                if (lead != null)
                  SliverToBoxAdapter(
                    child: ColoredBox(
                      color: colors.surfaceContainerLowest,
                      child: Padding(
                        padding: sides.copyWith(
                          top: AppSpacing.spaceXs,
                          bottom: AppSpacing.spaceXs,
                        ),
                        child: lead,
                      ),
                    ),
                  ),
                if (_pinned)
                  PinnedHeaderSliver(
                    child: KeyedSubtree(
                      key: const ValueKey('book-toolbar'),
                      child: toolbar,
                    ),
                  )
                else
                  SliverToBoxAdapter(child: toolbar),
                if (listHeader != null)
                  SliverToBoxAdapter(
                    child: Padding(padding: sides, child: listHeader),
                  ),
              ],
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

/// Gives [child] new semantics nodes each time it moves to another place in
/// the tree: the toolbar keeps its state (its focus, the text being searched)
/// while the list under it is replaced, and the web engine leaves nodes behind
/// when nodes move to another parent and change in the same frame.
class _FreshSemantics extends SingleChildRenderObjectWidget {
  const new({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFreshSemantics();
}

class _RenderFreshSemantics extends RenderProxyBox {
  @override
  void detach() {
    clearSemantics();
    super.detach();
  }
}
