import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/ads/ad_placement.dart';
import 'package:our_money/domain/ads/native_ad_rules.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/day_notes/day_note_use_cases.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/ads/ad_native_card.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/ads/native_ad_providers.dart';
import 'package:our_money/presentation/book/book_account_card.dart';
import 'package:our_money/presentation/book/book_calendar.dart';
import 'package:our_money/presentation/book/book_filter_bar.dart';
import 'package:our_money/presentation/book/book_notes.dart';
import 'package:our_money/presentation/book/book_period_rows.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_selection.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/book_summary.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/book_toolbar.dart';
import 'package:our_money/presentation/book/carry_over_row.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/day_note_card.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/memo.dart';
import 'package:our_money/presentation/common/record_button.dart';
import 'package:our_money/presentation/common/scope_note.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/import_export/export_sheet.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The content of the book tab, for `DestinationPage(body:)`.
Widget bookBody(BuildContext context, EdgeInsets padding) =>
    RowFocusGroup(child: BookBody(padding: padding));

/// The ⋮ button of the book's top bar (`book-more`, "Thêm"): its menu has
/// "Chọn" (`book-select`, Story 11.2) for a member who may record, on the day
/// list and S14, which starts the selection mode, and "Xuất"
/// (`book-export`), which opens the export sheet (S19, Story 5.1) with the
/// book's range as "Kỳ đang xem". Nothing while no household is shown. Every
/// role has the export, viewers too.
class BookMoreMenu extends ConsumerWidget {
  /// Creates the button.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(bookViewProvider.select((view) => view?.range));
    if (range == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    // Only the day list and S14 have rows to choose, and only a member who
    // may record changes them.
    final canSelect =
        ref.watch(canSelectRowsProvider) &&
        (windowClassOf(context) == WindowClass.expanded ||
            ref.watch(
              bookViewProvider.select((view) => view?.mode == BookViewMode.day),
            ));
    return PopupMenuButton<_BookMenuAction>(
      key: const ValueKey('book-more'),
      tooltip: l10n.bookMore,
      icon: const Icon(Symbols.more_vert_rounded),
      onSelected: (action) => switch (action) {
        _BookMenuAction.select =>
          ref.read(rowSelectionProvider.notifier).enter(),
        _BookMenuAction.export => unawaited(
          showExportSheet(context, viewedRange: range),
        ),
      },
      itemBuilder: (_) => [
        if (canSelect)
          PopupMenuItem(
            key: const ValueKey('book-select'),
            value: _BookMenuAction.select,
            child: Text(l10n.bookSelectAction),
          ),
        PopupMenuItem(
          key: const ValueKey('book-export'),
          value: _BookMenuAction.export,
          child: Text(l10n.exportTitle),
        ),
      ],
    );
  }
}

enum _BookMenuAction { select, export }

/// DESIGN `book-header-actions`: the "Chuyển khoản" (secondary) and "+ Giao
/// dịch mới" (primary) buttons after the ⋮ menu in the header of the
/// expanded Book. They open S11 ([openRecordForm]) on the transfer and the
/// expense tab and get the focus back when it closes. Nothing on compact and
/// medium windows (the plus button is there) and for a member who may not
/// record transactions (viewer, locked editor).
class BookHeaderActions extends ConsumerStatefulWidget {
  /// Creates the buttons.
  const new({super.key});

  @override
  ConsumerState<BookHeaderActions> createState() => _BookHeaderActionsState();
}

class _BookHeaderActionsState extends ConsumerState<BookHeaderActions> {
  final FocusNode _transfer = FocusNode(debugLabel: 'book-transfer');
  final FocusNode _newTransaction = FocusNode(debugLabel: 'book-new');

  @override
  void dispose() {
    _transfer.dispose();
    _newTransaction.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canRecord = ref.watch(
      currentHouseholdProvider.select(
        (state) =>
            shownHouseholdOf(state)
                ?.can(HouseholdPermission.recordTransactions) ??
            false,
      ),
    );
    if (!canRecord || windowClassOf(context) != WindowClass.expanded) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: AppSpacing.spaceSm),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RecordButton(
            key: const ValueKey('book-transfer'),
            label: l10n.recordKindTransfer,
            icon: Symbols.swap_horiz_rounded,
            style: RecordButtonStyle.secondary,
            focusNode: _transfer,
            onPressed: () => unawaited(
              openRecordForm(
                context,
                kind: TransactionKind.transfer,
                returnFocus: _transfer,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          RecordButton(
            key: const ValueKey('book-new-transaction'),
            label: l10n.bookNewTransaction,
            icon: Symbols.add_rounded,
            focusNode: _newTransaction,
            onPressed: () => unawaited(
              openRecordForm(
                context,
                kind: TransactionKind.expense,
                returnFocus: _newTransaction,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The book of the current household (FR-25), for the range and the view
/// chosen in this session ([bookViewProvider], by default the day list of
/// the current period).
///
/// On compact and medium windows it is S13: at the top the pinned
/// [BookToolbar] (Story 4.14: the `BookViewSwitcher`, the
/// [BookPeriodSelector] with the search and filter buttons, the
/// [SummaryStrip] of the range, whose totals are those of the days), then
/// the view under it:
///
/// - "Ngày": for each day a [DayGroup] block with its [DayGroupHeader] and
///   the [TransactionRow]s of the day, the blocks built lazily as they
///   scroll into view. Opened from a day of
///   the calendar, it starts at that day's group (or the older one nearest
///   to it), the newer days and the card above it.
/// - "Lịch": the [BookCalendar].
/// - "Tuần", "Tháng": the [BookPeriodRows], a row per week of the range
///   or per period of the year; "Tháng" always shows a year, its
///   selector going year by year.
/// - "Tổng kết": the [BookSummary], the expense of each account of the
///   range, adding up to the expense of the card.
///
/// On expanded windows it is S14, the [BookTable] of the range with the
/// [BookToolbar] above it (the selector, the search field and "Bộ lọc (n)"
/// in one row), and no switcher (the year when the session is on "Tháng").
///
/// The day list and S14 can be searched and filtered (Story 4.5, the
/// search field and the filter chips of the [BookToolbar]). While the book
/// is searched or filtered ([BookView.results]):
///
/// - "Ngày": only the rows of the results, under the strip "Tổng của kết
///   quả" ("N Giao dịch khớp", Thu, Chi, Còn lại of the results); no
///   result: that strip at 0 and "Không có Giao dịch khớp." with "Xoá bộ
///   lọc" ([BookNoMatch]).
/// - S14: the [BookAccountCard] instead of the strip when the book is
///   filtered on exactly one account (the strip "Tổng của kết quả"
///   otherwise), above the table of the results.
/// - The other views are not filtered and have no search or chips; the
///   filters stay for when the day list shows again.
///
/// - While the household or the ledger has its first load: the
///   [BookSkeleton], never a progress ring.
/// - A range without transactions: the strip at 0 and "Kỳ này chưa
///   có Giao dịch" ("Khoảng này…" for a range that is not a period), with
///   "Ghi Giao dịch" (S11) for a member who may record transactions.
/// - No household, or one that cannot be read: the book's own empty state.
///
/// No pull to refresh, no swipe to delete or to change the range.
/// Everything comes from the household's single ledger
/// ([bookViewProvider]), never a query of its own.
///
/// Inside a [RowFocusGroup], a row deleted from its details gives the
/// focus to the next row shown (across days), the one before when it was
/// the last, or the empty state of the range.
class BookBody extends ConsumerWidget {
  /// Creates the book, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // In selection mode (Story 11.2) the list keeps clear of the action bar,
    // which lies over the bottom of the body.
    final selecting =
        ref.watch(canSelectRowsProvider) &&
        ref.watch(rowSelectionProvider.select((state) => state.active));
    return BookSelectionLayer(
      bottom: padding.bottom,
      child: _content(
        context,
        ref,
        selecting
            ? padding.copyWith(bottom: padding.bottom + batchActionBarHeight)
            : padding,
        selecting: selecting,
      ),
    );
  }

  /// The native ad cards of the day list (Story 17.2), or `null` when the
  /// switches or the gate are off. [active] is false while the list is
  /// searched, filtered or in selection mode: then the cards stay out.
  _BookAds? _bookAds(WidgetRef ref, {required bool active}) {
    final config = ref.watch(
      adsConfigProvider.select(
        (c) => (
          on: c.enabled && c.bookNativeEnabled,
          every: c.bookNativeEveryDays,
          max: c.bookNativeMaxPerPeriod,
        ),
      ),
    );
    if (!config.on || !ref.watch(nativeAdsVisibleProvider)) return null;
    // Only so the list holds the newest set when it is shown again.
    ref.watch(nativeAdPoolProvider.select((pool) => pool.length));
    return _BookAds(
      active: active,
      everyDays: config.every,
      maxPerPeriod: config.max,
      // Read, not watched: an ad that loads later is for the next list.
      loaded: {
        for (final slot in ref.read(nativeAdPoolProvider).keys)
          if (slot.placement == AdPlacement.bookNative) slot.index,
      },
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    EdgeInsets padding, {
    required bool selecting,
  }) {
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(currentHouseholdProvider);
    final scrollPadding = padding.copyWith(
      top: padding.top + AppSpacing.spaceSmMd,
      bottom: padding.bottom + AppSpacing.spaceXl,
    );
    if (household.isLoading) {
      return SingleChildScrollView(
        padding: scrollPadding,
        child: const BookSkeleton(),
      );
    }
    final current = shownHouseholdOf(household);
    final view = ref.watch(bookViewProvider);
    if (current == null || view == null) {
      return EmptyState(
        icon: AppDestination.book.icon,
        title: AppDestination.book.emptyTitle(l10n),
        body: AppDestination.book.emptyBody(l10n),
        padding: padding,
      );
    }
    if (!view.loaded) {
      return SingleChildScrollView(
        padding: scrollPadding,
        child: const BookSkeleton(),
      );
    }
    final language = ref.watch(appLanguageProvider);
    final expanded = windowClassOf(context) == WindowClass.expanded;
    // The opening view of the user (Story 13.2), once per session; S14 has
    // no view switcher.
    final selection = ref.read(bookSelectionProvider.notifier);
    // It waits for the settings to load, so the default is never taken for
    // the user's choice.
    final opening = ref.watch(
      userSettingsProvider.select(
        (settings) => settings.hasValue
            ? settings.value?.bookOpeningView ?? BookOpeningView.day
            : null,
      ),
    );
    if (!expanded && opening != null && !selection.openingViewApplied) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        selection.applyOpeningView(opening);
      });
    }
    // Only the day list, S14 and the Notes view are searched and filtered;
    // the Notes view has no totals of transactions.
    final notesView = view.mode == BookViewMode.notes;
    final filterable =
        expanded ||
        view.mode == BookViewMode.day ||
        view.mode == BookViewMode.notes;
    final results = filterable && !notesView ? view.results : null;
    final shownDays = results ?? view.days;
    // The day list also shows the days that have a note and no transaction
    // (Story 11.3).
    final dayItems = _dayItems(shownDays, view.dayNotes);
    // Only "Ngày", "Lịch" and "Tổng kết" of a compact window carry the
    // remaining over: not S14 (the table), not a search or its results.
    final carryOver = expanded || results != null ? null : view.carryOver;
    final carryRow = carryOver == null
        ? null
        : CarryOverRow(
            minor: carryOver,
            currency: view.currency,
            language: language,
          );
    // On compact and medium windows the strip sits in the pinned toolbar
    // without its scope note, which goes to the top of the list; S14 keeps
    // the note with the strip.
    Widget? summary;
    if (notesView) {
      summary = null;
    } else if (results == null) {
      summary = SummaryStrip(
        income: view.income,
        expense: view.expense,
        currency: view.currency,
        language: language,
        carryOver: carryOver,
        inPeriod: view.kind == ReportRangeKind.period,
        showScope: false,
      );
    } else {
      final card = expanded ? _accountCard(ref, view, language) : null;
      summary =
          (card == null
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [card, const ScopeNote()],
                )) ??
          SummaryStrip(
            key: const ValueKey('book-results'),
            income: view.resultIncome,
            expense: view.resultExpense,
            currency: view.currency,
            language: language,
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
                    child: Text(l10n.bookSelectAllResults, maxLines: 1),
                  )
                : null,
            showScope: false,
          );
    }
    if (expanded && summary is SummaryStrip) {
      // S14: the scope note beside the strip, to keep the table high.
      summary = _StripWithScope(strip: summary);
    }
    final toolbar = BookToolbar(
      key: const ValueKey('book-toolbar-content'),
      view: view,
      filterable: filterable,
      summary: summary,
    );
    // What stays at the top of the list when the toolbar is pinned. The day
    // list keeps its scope note at its foot, so the first day starts high
    // (UX-DR432).
    final noteAtFoot = view.mode == BookViewMode.day && dayItems.isNotEmpty;
    final listHeader = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!noteAtFoot)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.spaceXs),
            child: ScopeNote(),
          ),
        if (carryRow != null) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          carryRow,
        ],
      ],
    );
    final rowFocus = RowFocusGroup.maybeOf(context)
      ?..order = [
        for (final day in shownDays)
          for (final entry in day.entries) entry.transaction.id,
      ];
    // Searched or filtered, a range without transactions has no match
    // either: the results card at 0 and "Không có Giao dịch khớp.".
    if (expanded && !notesView) {
      if (view.days.isEmpty && results == null) {
        return _emptyRange(current, view, rowFocus, toolbar, scrollPadding);
      }
      return BookTable(view: view, header: toolbar, padding: padding);
    }
    if (expanded) {
      // S14 has no switcher: the day notes are a list of their own, which
      // the toolbar's "Ghi chú" button opens and "Ngày" leaves.
      return BookNotes(view: view, header: toolbar, padding: padding);
    }
    return BookPinnedLayout(
      toolbar: toolbar,
      listHeader: listHeader,
      padding: padding,
      builder: (header, listPadding) => switch (view.mode) {
        BookViewMode.day
            when view.days.isEmpty &&
                view.dayNotes.isEmpty &&
                results == null =>
          _emptyRange(current, view, rowFocus, header, listPadding),
        BookViewMode.day => KeyedSubtree(
          // A new range or a new day to start at: a new list, at its start.
          key: ValueKey((view.range, view.focusDay)),
          child: _BookDayList(
            view: view,
            days: dayItems,
            header: header,
            padding: listPadding,
            language: language,
            canRecord:
                current.can(HouseholdPermission.recordTransactions) &&
                !selecting,
            selectable: current.can(HouseholdPermission.recordTransactions),
            ads: _bookAds(ref, active: results == null && !selecting),
            footer: dayItems.isEmpty ? null : const ScopeNote(),
            empty: dayItems.isEmpty
                ? (rowFocus == null
                      ? const BookNoMatch()
                      : Focus(
                          focusNode: rowFocus.emptyFocus,
                          child: const BookNoMatch(),
                        ))
                : null,
          ),
        ),
        BookViewMode.calendar => BookCalendar(
          view: view,
          header: header,
          padding: listPadding,
        ),
        BookViewMode.week || BookViewMode.month when view.days.isEmpty =>
          _emptyRange(current, view, rowFocus, header, listPadding),
        BookViewMode.week || BookViewMode.month => BookPeriodRows(
          view: view,
          header: header,
          padding: listPadding,
        ),
        BookViewMode.summary when view.days.isEmpty => _emptyRange(
          current,
          view,
          rowFocus,
          header,
          listPadding,
        ),
        BookViewMode.summary => BookSummary(
          view: view,
          header: header,
          padding: listPadding,
        ),
        BookViewMode.notes => BookNotes(
          view: view,
          header: header,
          padding: listPadding,
        ),
      },
    );
  }

  /// The empty state of a range without transactions under [header].
  static Widget _emptyRange(
    CurrentHousehold household,
    BookView view,
    RowFocusController? rowFocus,
    Widget header,
    EdgeInsets padding,
  ) {
    final empty = BookEmptyPeriod(
      household: household,
      inPeriod: view.kind == ReportRangeKind.period,
    );
    return SingleChildScrollView(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (rowFocus == null)
            empty
          else
            Focus(focusNode: rowFocus.emptyFocus, child: empty),
        ],
      ),
    );
  }

  /// The account card of S14 while the book is filtered on exactly one
  /// live account ([bookAccountStatementProvider]); `null` otherwise.
  static Widget? _accountCard(
    WidgetRef ref,
    BookView view,
    AppLanguage language,
  ) {
    final statement = ref.watch(bookAccountStatementProvider);
    if (statement == null) return null;
    final account = ref
        .watch(bookSnapshotProvider)
        .account(view.filter.accountIds.single);
    if (account == null) return null;
    return BookAccountCard(
      account: account,
      statement: statement,
      range: view.filter.effectiveRange(view.range),
      language: language,
    );
  }
}

/// The strip of totals with its scope note beside it when the window is
/// wide enough (S14), under it otherwise or at large text.
class _StripWithScope extends StatelessWidget {
  const new({required this.strip});

  final SummaryStrip strip;

  /// The narrowest width the strip and the note share a row in.
  static const double _sideBySideWidth = 840;

  /// The widest the strip gets when the note is beside it.
  static const double _stripMaxWidth = 560;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final large = MediaQuery.textScalerOf(context).scale(10) / 10 >= 1.3;
      if (constraints.maxWidth < _sideBySideWidth || large) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [strip, const ScopeNote()],
        );
      }
      return Row(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _stripMaxWidth),
            child: strip,
          ),
          const SizedBox(width: AppSpacing.spaceMd),
          const Expanded(child: ScopeNote()),
        ],
      );
    },
  );
}

/// The day list of the book ("Ngày"): [header], then for each of [days]
/// its [DayGroupHeader] and rows, built lazily; with no day, [empty]
/// under [header].
///
/// With a [BookView.focusDay], the list starts at the group of that day,
/// or of the older day nearest to it (the newer days and [header] are
/// above it, in a sliver that grows upwards from the `center` sliver); with
/// no such day, at the end of the list.
class _BookDayList extends StatefulWidget {
  const new({
    required this.view,
    required this.days,
    required this.header,
    required this.padding,
    required this.language,
    required this.canRecord,
    required this.selectable,
    this.ads,
    this.footer,
    this.empty,
  });

  final BookView view;
  final _BookAds? ads;
  final List<_DayItem> days;
  final Widget? empty;
  final Widget? footer;
  final Widget header;
  final EdgeInsets padding;
  final AppLanguage language;

  /// Whether the user may record: a day heading then opens S11 on its day
  /// (not in selection mode).
  final bool canRecord;

  /// Whether the rows can be chosen (the user may record).
  final bool selectable;

  @override
  State<_BookDayList> createState() => _BookDayListState();
}

/// What the day list needs to put native ad cards between its day blocks.
@immutable
class _BookAds {
  const new({
    required this.active,
    required this.everyDays,
    required this.maxPerPeriod,
    required this.loaded,
  });

  /// Whether cards show now (not while searching, filtering or selecting).
  final bool active;
  final int everyDays;
  final int maxPerPeriod;

  /// The slots whose ad was loaded when the list was built.
  final Set<int> loaded;
}

/// A native ad card between two day blocks: the [slot]th of the list.
@immutable
class _AdItem {
  const new(this.slot);

  final int slot;
}

class _BookDayListState extends State<_BookDayList> {
  late final ScrollController _controller;

  /// The slots with an ad loaded when this list was built or last shown: an
  /// ad that loads later is not inserted into the list being read.
  late Set<int> _loadedAds = {...?widget.ads?.loaded};
  bool _wasActive = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Shown again after another tab: the list counts as built again.
    final active = TickerMode.valuesOf(context).enabled;
    if (active && !_wasActive) _loadedAds = {...?widget.ads?.loaded};
    _wasActive = active;
  }

  @override
  void initState() {
    super.initState();
    final focus = widget.view.focusDay;
    final anchored = focus != null && _anchorDayIndex(widget.days, focus) >= 0;
    // Anchored, offset 0 puts the day's group at the top of the viewport,
    // under the top bar: start that far up, so the group shows below it.
    _controller = ScrollController(
      initialScrollOffset: anchored ? -widget.padding.top : 0,
    );
    if (focus != null && _anchorDayIndex(widget.days, focus) < 0) {
      // No group on or before the day: the end of the list. A lazy list
      // knows its full length only once its end is built: jump again
      // until it holds.
      var tries = 0;
      void toEnd(Duration _) {
        if (!mounted || !_controller.hasClients) return;
        final position = _controller.position;
        if (position.pixels == position.maxScrollExtent || tries++ > 5) {
          return;
        }
        _controller.jumpTo(position.maxScrollExtent);
        WidgetsBinding.instance.addPostFrameCallback(toEnd);
      }

      WidgetsBinding.instance.addPostFrameCallback(toEnd);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The index in [days] (newest first) of the newest day on or before
  /// [focus]; −1 when there is none.
  static int _anchorDayIndex(List<_DayItem> days, CalendarDay focus) =>
      days.indexWhere((day) => !day.day.isAfter(focus));

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final days = widget.days;
    final padding = widget.padding;
    // One block per day: a day's rows are built with its block, the days
    // lazily as they scroll into view.
    final focus = view.focusDay;
    final anchorDay = focus == null ? -1 : _anchorDayIndex(days, focus);
    final items = _withAds(days);
    final empty = widget.empty;
    if (anchorDay < 0) {
      return CustomScrollView(
        key: const ValueKey('book-list'),
        controller: _controller,
        slivers: [
          SliverPadding(
            padding: padding.copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(child: widget.header),
          ),
          SliverPadding(
            padding: padding.copyWith(
              top: 0,
              bottom: widget.footer == null ? padding.bottom : 0,
            ),
            sliver: items.isEmpty && empty != null
                ? SliverToBoxAdapter(child: empty)
                : _items(items),
          ),
          ?_footer(padding),
        ],
      );
    }
    // The ad cards shift the day's place in the list.
    final split = items.indexWhere((item) => identical(item, days[anchorDay]));
    return CustomScrollView(
      key: const ValueKey('book-list'),
      controller: _controller,
      center: const ValueKey('book-list-anchor'),
      slivers: [
        SliverPadding(
          padding: padding.copyWith(bottom: 0),
          sliver: SliverToBoxAdapter(child: widget.header),
        ),
        SliverPadding(
          padding: padding.copyWith(top: 0, bottom: 0),
          // Grows upwards from the anchor: the item just above it first.
          sliver: _items(items.sublist(0, split).reversed.toList()),
        ),
        SliverPadding(
          key: const ValueKey('book-list-anchor'),
          padding: padding.copyWith(
            top: 0,
            bottom: widget.footer == null ? padding.bottom : 0,
          ),
          sliver: _items(items.sublist(split)),
        ),
        ?_footer(padding),
      ],
    );
  }

  /// The footer under the last day: the scope note of the totals.
  Widget? _footer(EdgeInsets padding) {
    final footer = widget.footer;
    if (footer == null) return null;
    return SliverPadding(
      padding: padding.copyWith(top: 0),
      sliver: SliverToBoxAdapter(child: footer),
    );
  }

  /// [days] with the ad cards between them: after the 8th, 16th and 24th day
  /// block with transactions (by the settings), each only when its ad was
  /// loaded, and never while the list is searched, filtered or selected.
  List<Object> _withAds(List<_DayItem> days) {
    final ads = widget.ads;
    if (ads == null || !ads.active || _loadedAds.isEmpty) return [...days];
    final withTransactions = days.where((day) => day.book != null).length;
    final after = bookAdSlots(
      withTransactions,
      everyDays: ads.everyDays,
      maxPerPeriod: ads.maxPerPeriod,
    );
    final items = <Object>[];
    var blocks = 0;
    for (final day in days) {
      items.add(day);
      if (day.book == null) continue;
      blocks++;
      final slot = after.indexOf(blocks);
      if (slot >= 0 && _loadedAds.contains(slot)) items.add(_AdItem(slot));
    }
    return items;
  }

  /// The blocks of [items] (a [DayGroup] each, or an ad card), built lazily.
  Widget _items(List<Object> items) {
    final view = widget.view;
    // Where each keyed block is now, so a row keeps its element (and the
    // focus it gets back from S12) when days come or go above it.
    final indexByKey = <Key, int>{
      for (final (index, item) in items.indexed) _keyOf(item): index,
    };
    return SliverList.builder(
      itemCount: items.length,
      findChildIndexCallback: (key) => indexByKey[key],
      itemBuilder: (context, index) {
        final day = items[index];
        if (day is _AdItem) {
          // Between two blocks, `space-sm` under the one above.
          return NativeAdSlotView(
            key: _keyOf(day),
            slot: bookNativeSlot(day.slot),
          );
        }
        day as _DayItem;
        return Padding(
          key: _keyOf(day),
          padding: const EdgeInsets.only(top: DayGroup.dayGroupGap),
          // A block is built again only when its own day changes: editing
          // a transaction of one day leaves the rows of the others alone.
          child: Memo(
            inputs: (
              day,
              widget.language,
              widget.canRecord,
              widget.selectable,
              view.today,
              view.currency,
            ),
            builder: (context) => _dayBlock(context, day, view),
          ),
        );
      },
    );
  }

  Widget _dayBlock(BuildContext context, _DayItem day, BookView view) =>
      DayGroup(
        header: DayGroupHeader(
          key: ValueKey('book-day-${day.day.iso}'),
          day: day.day,
          today: view.today,
          income: day.book?.income ?? 0,
          expense: day.book?.expense ?? 0,
          currency: view.currency,
          language: widget.language,
          onRecord: widget.canRecord
              ? (focus) => unawaited(
                  openRecordForm(
                    context,
                    kind: TransactionKind.expense,
                    date: day.day,
                    returnFocus: focus,
                  ),
                )
              : null,
        ),
        rows: [
          for (final note in day.notes)
            DayNoteCard(note: note, editable: widget.canRecord),
          for (final entry in day.book?.entries ?? const <BookEntry>[])
            KeyedSubtree(
              key: ValueKey('book-row-${entry.transaction.id}'),
              child: TransactionRow(
                entry: entry,
                moment: TransactionRowMoment.time,
                selectable: widget.selectable,
              ),
            ),
        ],
      );

  static Key _keyOf(Object item) => switch (item) {
    _DayItem(:final day) => ValueKey('book-group-${day.iso}'),
    _AdItem(:final slot) => ValueKey('book-ad-$slot'),
    _ => throw ArgumentError.value(item, 'item'),
  };
}

/// One day block of the day list: the day, its transactions (`null` for a day
/// with a note and no transaction) and its notes, oldest first.
@immutable
class _DayItem {
  const new(this.day, this.book, this.notes);

  final CalendarDay day;
  final BookDay? book;
  final List<DayNote> notes;

  @override
  bool operator ==(Object other) =>
      other is _DayItem &&
      other.day == day &&
      other.book == book &&
      listEquals(other.notes, notes);

  @override
  int get hashCode => Object.hash(day, book, Object.hashAll(notes));
}

/// [days] with the days of [notes] that have no transaction, newest first;
/// each day with its notes in the order they were written.
List<_DayItem> _dayItems(List<BookDay> days, List<DayNote> notes) {
  if (notes.isEmpty) {
    return [for (final day in days) _DayItem(day.day, day, const [])];
  }
  final byDay = dayNotesByDay(notes);
  final items = <String, _DayItem>{
    for (final day in days)
      day.day.iso: _DayItem(day.day, day, byDay[day.day.iso] ?? const []),
  };
  for (final MapEntry(:key, :value) in byDay.entries) {
    final day = CalendarDay.tryParse(key);
    if (day != null && !items.containsKey(key)) {
      items[key] = _DayItem(day, null, value);
    }
  }
  return items.values.toList()..sort((a, b) => b.day.iso.compareTo(a.day.iso));
}

/// "Kỳ này chưa có Giao dịch" under the strip of an empty period
/// ("Khoảng này chưa có Giao dịch" unless [inPeriod]), with "Ghi Giao
/// dịch" (S11, an expense) for a member of [household] who may record
/// transactions.
class BookEmptyPeriod extends StatefulWidget {
  /// Creates the empty state of [household]'s range.
  const new({super.key, required this.household, this.inPeriod = true});

  /// The household shown.
  final CurrentHousehold household;

  /// Whether the range shown is a period.
  final bool inPeriod;

  @override
  State<BookEmptyPeriod> createState() => _BookEmptyPeriodState();
}

class _BookEmptyPeriodState extends State<BookEmptyPeriod> {
  final FocusNode _record = FocusNode(debugLabel: 'BookEmptyRecord');

  @override
  void dispose() {
    _record.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      key: const ValueKey('book-empty-period'),
      icon: AppDestination.book.icon,
      title: widget.inPeriod
          ? l10n.bookEmptyPeriodTitle
          : l10n.bookEmptyRangeTitle,
      body: widget.inPeriod
          ? l10n.bookEmptyPeriodBody
          : l10n.bookEmptyRangeBody,
      action: widget.household.can(HouseholdPermission.recordTransactions)
          ? FilledButton(
              key: const ValueKey('book-empty-record'),
              focusNode: _record,
              onPressed: () => unawaited(
                openRecordForm(
                  context,
                  kind: TransactionKind.expense,
                  returnFocus: _record,
                ),
              ),
              child: Text(l10n.bookRecordTransaction),
            )
          : null,
    );
  }
}
