import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show listEquals, precisionErrorTolerance;
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/ads/native_ad_rules.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/day_notes/day_note_use_cases.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/presentation/ads/ad_native_card.dart';
import 'package:our_money/presentation/ads/native_ad_providers.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/day_note_card.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/memo.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The day list of the book ("Ngày") and of the details of an account (S26)
/// on compact and medium windows: [headerSlivers], then for each of [days]
/// its band ([DayGroupHeader]) and rows, from edge to edge, built lazily; with
/// no day, [empty].
///
/// With a [BookView.focusDay], the list starts at the group of that day, or of
/// the older day nearest to it (the newer days and the header are above it);
/// with no such day, at the end of the list.
class LedgerDayList extends StatefulWidget {
  /// Creates the list of [days] of [view].
  const new({
    super.key,
    required this.view,
    required this.days,
    required this.headerSlivers,
    required this.padding,
    required this.language,
    required this.canRecord,
    required this.selectable,
    this.ads,
    this.footer,
    this.empty,
  });

  /// The page shown.
  final BookView view;

  /// The ad cards between the days, or `null` for none.
  final LedgerAds? ads;

  /// The days shown, newest first.
  final List<LedgerDayItem> days;

  /// What shows when there is no day.
  final Widget? empty;

  /// What shows under the last day.
  final Widget? footer;

  /// The slivers the list starts with.
  final List<Widget> headerSlivers;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  /// The language of the days and the amounts.
  final AppLanguage language;

  /// Whether the user may record: the band of a day then opens S11 on its day
  /// (not in selection mode).
  final bool canRecord;

  /// Whether the rows can be chosen (the user may record).
  final bool selectable;

  @override
  State<LedgerDayList> createState() => _LedgerDayListState();
}

/// What the day list needs to put native ad cards between its day blocks.
@immutable
class LedgerAds {
  /// Creates the settings.
  const new({
    required this.active,
    required this.everyDays,
    required this.maxPerPeriod,
    required this.loaded,
  });

  /// Whether cards show now (not while searching, filtering or selecting).
  final bool active;

  /// How many days are between two cards.
  final int everyDays;

  /// The most cards of a range.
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

class _LedgerDayListState extends State<LedgerDayList> {
  final ScrollController _controller = ScrollController();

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

  /// Whether the list is still on its way to the day it starts at: it does
  /// not show before it is there.
  bool _settling = false;

  /// Space under the last day, so a day near the end can be at the top.
  double _tail = 0;
  final GlobalKey _anchorKey = GlobalKey(debugLabel: 'ledger-anchor-day');

  @override
  void initState() {
    super.initState();
    final focus = widget.view.focusDay;
    if (focus == null || widget.days.isEmpty) return;
    _settling = true;
    final toEnd = _anchorDayIndex(widget.days, focus) < 0;
    WidgetsBinding.instance.addPostFrameCallback((_) => _settle(toEnd: toEnd));
  }

  /// Scrolls to the day the list starts at, or to its end: a lazy list knows
  /// where a day is only once it is built, so it goes on until it is.
  Future<void> _settle({required bool toEnd}) async {
    for (var tries = 0; tries < 60; tries++) {
      if (!mounted || !_controller.hasClients) return;
      final position = _controller.position;
      final day = _anchorKey.currentContext?.findRenderObject();
      if (!toEnd && day != null && day.attached) {
        final top = RenderAbstractViewport.of(day).getOffsetToReveal(day, 0);
        final missing = top.offset - position.maxScrollExtent;
        if (missing > precisionErrorTolerance) {
          setState(() => _tail = missing);
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted || !_controller.hasClients) return;
        }
        _controller.jumpTo(
          top.offset.clamp(0, _controller.position.maxScrollExtent),
        );
        break;
      }
      final next = toEnd
          ? position.maxScrollExtent
          : math.min(
              position.pixels + position.viewportDimension * 3,
              position.maxScrollExtent,
            );
      if (next == position.pixels) break;
      position.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
    }
    if (mounted) setState(() => _settling = false);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The index in [days] (newest first) of the newest day on or before
  /// [focus]; −1 when there is none.
  static int _anchorDayIndex(List<LedgerDayItem> days, CalendarDay focus) =>
      days.indexWhere((day) => !day.day.isAfter(focus));

  @override
  Widget build(BuildContext context) {
    final padding = widget.padding;
    // The rows run from edge to edge, with their own space at the sides.
    final sides = EdgeInsets.only(
      left: math.max(0, padding.left - AppSpacing.spaceMd),
      right: math.max(0, padding.right - AppSpacing.spaceMd),
    );
    // One block per day: a day's rows are built with its block, the days
    // lazily as they scroll into view.
    final items = _withAds(widget.days);
    final empty = widget.empty;
    return Opacity(
      opacity: _settling ? 0 : 1,
      child: CustomScrollView(
        key: ValueKey('${_prefix}list'),
        controller: _controller,
        slivers: [
          ...widget.headerSlivers,
          SliverPadding(
            padding: (items.isEmpty ? padding : sides).copyWith(
              top: 0,
              bottom: widget.footer == null ? padding.bottom : 0,
            ),
            sliver: items.isEmpty && empty != null
                ? SliverToBoxAdapter(child: empty)
                : _items(items),
          ),
          ?_footer(padding),
          if (_tail > 0) SliverToBoxAdapter(child: SizedBox(height: _tail)),
        ],
      ),
    );
  }

  /// The start of the keys of the list.
  String get _prefix =>
      widget.view.accountId == null ? 'book-' : 'account-detail-';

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
  List<Object> _withAds(List<LedgerDayItem> days) {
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
    final focus = view.focusDay;
    final anchorIndex = focus == null
        ? -1
        : _anchorDayIndex(widget.days, focus);
    final anchor = anchorIndex < 0 ? null : widget.days[anchorIndex].day;
    final showMonth = ledgerShowsMonth(view);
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
          return Padding(
            key: _keyOf(day),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.spaceMd,
              0,
              AppSpacing.spaceMd,
              AppSpacing.spaceSm,
            ),
            child: NativeAdSlotView(slot: bookNativeSlot(day.slot)),
          );
        }
        day as LedgerDayItem;
        final block = KeyedSubtree(
          key: _keyOf(day),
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
              view.closingBalances[day.day],
              view.accountId,
              showMonth,
            ),
            builder: (context) => _dayBlock(context, day, view),
          ),
        );
        return day.day == anchor
            ? KeyedSubtree(
                key: _keyOf(day),
                child: SizedBox(key: _anchorKey, child: block.child),
              )
            : block;
      },
    );
  }

  Widget _dayBlock(BuildContext context, LedgerDayItem day, BookView view) =>
      DayGroup(
        flat: true,
        header: DayGroupHeader(
          key: ValueKey('book-day-${day.day.iso}'),
          account: view.accountId != null,
          closingBalance: view.closingBalances[day.day],
          showMonth: ledgerShowsMonth(view),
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
                    accountId: view.accountId,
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
              key: ValueKey('$_rowPrefix${entry.transaction.id}'),
              child: TransactionRow(
                entry: entry,
                moment: TransactionRowMoment.none,
                accountId: view.accountId,
                selectable: widget.selectable,
              ),
            ),
        ],
      );

  String get _rowPrefix =>
      widget.view.accountId == null ? 'book-row-' : 'account-detail-tx-';

  Key _keyOf(Object item) => switch (item) {
    LedgerDayItem(:final day) => ValueKey(
      widget.view.accountId == null
          ? 'book-group-${day.iso}'
          : 'account-detail-day-${day.iso}',
    ),
    _AdItem(:final slot) => ValueKey('book-ad-$slot'),
    _ => throw ArgumentError.value(item, 'item'),
  };
}

/// One day block of the day list: the day, its transactions (`null` for a day
/// with a note and no transaction) and its notes, oldest first.
@immutable
class LedgerDayItem {
  /// Creates the block of [day].
  const new(this.day, this.book, this.notes);

  /// The day.
  final CalendarDay day;

  /// Its transactions.
  final BookDay? book;

  /// Its notes.
  final List<DayNote> notes;

  @override
  bool operator ==(Object other) =>
      other is LedgerDayItem &&
      other.day == day &&
      other.book == book &&
      listEquals(other.notes, notes);

  @override
  int get hashCode => Object.hash(day, book, Object.hashAll(notes));
}

/// [days] with the days of [notes] that have no transaction, newest first;
/// each day with its notes in the order they were written.
List<LedgerDayItem> ledgerDayItems(List<BookDay> days, List<DayNote> notes) {
  if (notes.isEmpty) {
    return [for (final day in days) LedgerDayItem(day.day, day, const [])];
  }
  final byDay = dayNotesByDay(notes);
  final items = <String, LedgerDayItem>{
    for (final day in days)
      day.day.iso: LedgerDayItem(day.day, day, byDay[day.day.iso] ?? const []),
  };
  for (final MapEntry(:key, :value) in byDay.entries) {
    final day = CalendarDay.tryParse(key);
    if (day != null && !items.containsKey(key)) {
      items[key] = LedgerDayItem(day, null, value);
    }
  }
  return items.values.toList()..sort((a, b) => b.day.iso.compareTo(a.day.iso));
}

/// Whether the bands of [view] name the month too: its range has days of more
/// than one.
bool ledgerShowsMonth(BookView view) {
  final range = view.filter.effectiveRange(view.range);
  return range.first.month != range.last.month ||
      range.first.year != range.last.year;
}
