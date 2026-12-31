import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/ads/ad_placement.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/ads/native_ad_providers.dart';
import 'package:our_money/presentation/book/book_account_card.dart';
import 'package:our_money/presentation/book/book_calendar.dart';
import 'package:our_money/presentation/book/book_filter_bar.dart';
import 'package:our_money/presentation/book/book_notes.dart';
import 'package:our_money/presentation/book/book_notices.dart';
import 'package:our_money/presentation/book/book_period_rows.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_selection.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/book_summary.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/book_toolbar.dart';
import 'package:our_money/presentation/book/book_view_switcher.dart';
import 'package:our_money/presentation/book/carry_over_row.dart';
import 'package:our_money/presentation/book/ledger_day_list.dart';
import 'package:our_money/presentation/book/ledger_scope.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/record_button.dart';
import 'package:our_money/presentation/common/scope_note.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/import_export/export_sheet.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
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
  const new({super.key, this.accountId, this.canTransfer = true});

  /// The account the forms open on (its details); `null` for the book.
  final String? accountId;

  /// Whether "Chuyển khoản" shows: not for a private gold account, which is
  /// never the source of a transfer.
  final bool canTransfer;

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
          if (widget.canTransfer) ...[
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
                  transferPrefill: widget.accountId == null
                      ? null
                      : TransferPrefill(fromAccountId: widget.accountId),
                  returnFocus: _transfer,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
          ],
          RecordButton(
            key: const ValueKey('book-new-transaction'),
            label: l10n.bookNewTransaction,
            icon: Symbols.add_rounded,
            focusNode: _newTransaction,
            onPressed: () => unawaited(
              openRecordForm(
                context,
                kind: TransactionKind.expense,
                accountId: widget.accountId,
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
/// On compact and medium windows it is S13: the [BookViewSwitcher], the
/// pinned [BookToolbar] (the range with the search and filter buttons, the
/// [LedgerTotals] of the range, with the net worth at its end), then
/// the view under it:
///
/// - "Ngày": the [LedgerDayList], shared with the details of an account. Opened
/// from a day of
///   the calendar, it starts at that day's group (or the older one nearest
///   to it), the newer days and the card above it.
/// - "Lịch": the [BookCalendar].
/// - "Tuần", "Tháng": the [BookPeriodRows], a row per week of the range
///   or per period of the year; "Tháng" always shows a year, its
///   selector going year by year.
/// - "Tổng kết": the [BookSummary], the expense of each account of the
///   range, adding up to the expense of the card.
///
/// On expanded windows it is S14, the [BookTable] of the range (the search
/// and filters are in the title row, or above it), and no switcher (the year
/// when the session is on "Tháng").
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
/// On compact and medium windows a swipe to the left or right goes to the
/// next or previous range ([LedgerPinnedLayout]). No pull to refresh, no
/// swipe to delete.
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
        ref.watch(rowSelectionProvider.select((state) => state.activeIn(null)));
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
  LedgerAds? _bookAds(WidgetRef ref, {required bool active}) {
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
    return LedgerAds(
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
    final dayItems = ledgerDayItems(shownDays, view.dayNotes);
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
    // The card of the one account S14 is filtered on, above the table.
    final accountCard = expanded && results != null
        ? _accountCard(ref, view, language)
        : null;
    final totals = LedgerTotals(view: view, results: results != null);
    final notices = BookNotices(householdId: current.id);
    final toolbar = BookToolbar(
      key: const ValueKey('book-toolbar-content'),
      view: view,
      filterable: filterable,
      summary: expanded
          ? accountCard
          : notesView
          ? null
          : totals,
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
      return BookTable(
        view: view,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [notices, toolbar],
        ),
        summary: LedgerSummaryBar(view: view, totals: totals),
        empty: BookEmptyPeriod(
          household: current,
          inPeriod: view.kind == ReportRangeKind.period,
        ),
        footer: const ScopeNote(),
        padding: padding,
      );
    }
    if (expanded) {
      // S14 has no switcher: the day notes are a list of their own, which
      // the "Ghi chú" button opens and "Ngày" leaves.
      return BookNotes(
        view: view,
        headerSlivers: [
          SliverPadding(
            padding: padding.copyWith(
              top: padding.top + AppSpacing.spaceSmMd,
              bottom: 0,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [notices, toolbar],
              ),
            ),
          ),
        ],
        padding: padding,
      );
    }
    return LedgerPinnedLayout(
      lead: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          notices,
          BookViewSwitcher(
            selected: view.mode,
            onSelected: selection.selectMode,
          ),
        ],
      ),
      toolbar: toolbar,
      listHeader: listHeader,
      padding: padding,
      onStep: selecting || notesView
          ? null
          : (step) => stepLedger(ref, view, step),
      builder: (slivers, listPadding) => switch (view.mode) {
        BookViewMode.day
            when view.days.isEmpty &&
                view.dayNotes.isEmpty &&
                results == null =>
          _emptyRange(current, view, rowFocus, slivers, listPadding),
        BookViewMode.day => KeyedSubtree(
          // A new range or a new day to start at: a new list, at its start.
          key: ValueKey((view.range, view.focusDay)),
          child: LedgerDayList(
            view: view,
            days: dayItems,
            headerSlivers: slivers,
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
          headerSlivers: slivers,
          padding: listPadding,
        ),
        BookViewMode.week || BookViewMode.month || BookViewMode.summary
            when view.days.isEmpty =>
          _emptyRange(current, view, rowFocus, slivers, listPadding),
        BookViewMode.week || BookViewMode.month => BookPeriodRows(
          view: view,
          headerSlivers: slivers,
          padding: listPadding,
        ),
        BookViewMode.summary => BookSummary(
          view: view,
          headerSlivers: slivers,
          padding: listPadding,
        ),
        BookViewMode.notes => BookNotes(
          view: view,
          headerSlivers: slivers,
          padding: listPadding,
        ),
      },
    );
  }

  /// The empty state of a range without transactions under [headerSlivers].
  static Widget _emptyRange(
    CurrentHousehold household,
    BookView view,
    RowFocusController? rowFocus,
    List<Widget> headerSlivers,
    EdgeInsets padding,
  ) {
    final empty = BookEmptyPeriod(
      household: household,
      inPeriod: view.kind == ReportRangeKind.period,
    );
    return CustomScrollView(
      slivers: [
        ...headerSlivers,
        SliverPadding(
          padding: padding,
          sliver: SliverToBoxAdapter(
            child: rowFocus == null
                ? empty
                : Focus(focusNode: rowFocus.emptyFocus, child: empty),
          ),
        ),
      ],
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

/// "Kỳ này chưa có Giao dịch" under the strip of an empty period
/// ("Khoảng này chưa có Giao dịch" unless [inPeriod]), with "Ghi Giao
/// dịch" (S11, an expense) for a member of [household] who may record
/// transactions. A household without any money account is told to create one
/// first (Story 24.15): there is nothing to record on before that.
class BookEmptyPeriod extends ConsumerStatefulWidget {
  /// Creates the empty state of [household]'s range.
  const new({super.key, required this.household, this.inPeriod = true});

  /// The household shown.
  final CurrentHousehold household;

  /// Whether the range shown is a period.
  final bool inPeriod;

  @override
  ConsumerState<BookEmptyPeriod> createState() => _BookEmptyPeriodState();
}

class _BookEmptyPeriodState extends ConsumerState<BookEmptyPeriod> {
  final FocusNode _record = FocusNode(debugLabel: 'BookEmptyRecord');

  @override
  void dispose() {
    _record.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final withoutAccount = ref.watch(
      ledgerStateProvider.select(
        (state) => switch (state.value) {
          final ledger? when ledger.loaded => ledger.snapshot.accounts.every(
            (account) => account.deletedAt != null,
          ),
          _ => false,
        },
      ),
    );
    if (withoutAccount) {
      final canCreate = widget.household.can(
        HouseholdPermission.manageAccountsAndCategories,
      );
      return EmptyState(
        key: const ValueKey('book-no-accounts'),
        icon: AppDestination.accounts.icon,
        title: l10n.emptyMoneyAccountsTitle,
        body: canCreate
            ? l10n.homeNoMoneyAccountsOwnerBody
            : l10n.homeNoMoneyAccountsOthersBody,
        action: canCreate
            ? FilledButton(
                onPressed: () => context.go(AppRoutes.accounts),
                child: Text(l10n.homeCreateMoneyAccount),
              )
            : null,
      );
    }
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
