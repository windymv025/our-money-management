import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/book_filter_bar.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_selection.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/ledger_day_list.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/events/event_chip.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/shell/keyboard_hub.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/sync/sync_row_notice.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The smallest widths of the columns that scroll sideways, in order: Ngày,
/// Loại, Danh mục, Tài khoản tiền, Ghi chú, Người tạo. Wider tables share
/// the extra width out in the same proportions.
const List<double> bookTableColumnMinWidths = [280, 180, 180];

/// Width of the checkbox column of a member who may record (Story 11.2).
const double bookTableCheckboxWidth = 48;

/// Width of the "Số tiền" column, which stays on the right edge.
const double bookTableAmountWidth = 152;

/// Minimum height of a row of the book table (DESIGN `book-table`
/// `rowMinHeight`).
const double bookTableRowMinHeight = 48;

/// How many rows Page Up and Page Down move.
const int bookTablePageRows = 10;

/// How far ← and → scroll the columns sideways.
const double bookTableHorizontalStep = 48;

/// Scroll controllers that keep one horizontal offset: when one of them
/// scrolls, the others jump to the same offset, and a new one starts at
/// it. The book table gives one to its heading row and one to each row, so
/// the columns move together.
class LinkedScrollGroup {
  final Set<ScrollController> _controllers = {};
  double _offset = 0;
  bool _syncing = false;

  /// The offset every controller of the group is at.
  double get offset => _offset;

  /// A new controller of the group, at the offset the others are at (a
  /// position may have clamped [offset] since it was last set). Give it
  /// back with [detach].
  ScrollController attach() {
    var start = _offset;
    for (final other in _controllers) {
      if (other.hasClients) {
        start = other.offset;
        break;
      }
    }
    final controller = ScrollController(initialScrollOffset: start);
    controller.addListener(() => _moved(controller));
    _controllers.add(controller);
    return controller;
  }

  /// Takes [controller] out of the group and disposes it.
  void detach(ScrollController controller) {
    _controllers.remove(controller);
    controller.dispose();
  }

  /// Scrolls every controller by [delta], within the range of the
  /// positions.
  void scrollBy(double delta) {
    for (final controller in _controllers) {
      if (!controller.hasClients) continue;
      final position = controller.position;
      final target = (position.pixels + delta).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      // Its listener moves the others.
      controller.jumpTo(target);
      return;
    }
  }

  void _moved(ScrollController source) {
    if (_syncing || !source.hasClients) return;
    _syncing = true;
    try {
      _offset = source.offset;
      for (final controller in _controllers) {
        if (identical(controller, source) || !controller.hasClients) continue;
        if (controller.offset != _offset) controller.jumpTo(_offset);
      }
    } finally {
      _syncing = false;
    }
  }
}

/// S14 `book-table` (expanded windows, FR-25), of the book and of the details
/// of an account: the [header] (search, filters, what the page adds), then a
/// `surface-container-lowest` card
/// (`rounded.md`, `level-1`) holding the [summary] (range and totals) and the
/// heading row (`surface-container-low`, `label-md`, each cell a heading),
/// which stay on top while the rows scroll, then for each day its band
/// ([DayGroupHeader]) and one row per transaction, newest first, built
/// lazily: the rows of the results ([BookView.results]) while [view] is
/// searched or filtered. Without rows, [empty] is in the card, or "Không có
/// Giao dịch khớp." ([BookNoMatch]) for a search. The caption ("Giao dịch ·
/// 05/11/2026 – 04/12/2026 · mới nhất trước") is read by screen readers
/// only.
///
/// The columns are Danh mục (the category in bold, then its parent;
/// "Nguồn → Đích · Chuyển khoản" for a transfer; the `pending-pill`, the
/// `row-tag`s and the name of another member who recorded it under it), Tài
/// khoản tiền ("Nguồn → Đích" for a transfer), Ghi chú (one line) and Số
/// tiền (with the fee line). Every column but "Số tiền" scrolls sideways
/// together when the table is narrower than they are, with a scroll bar under
/// the heading row; "Số tiền" stays on the right edge.
///
/// The table is one Tab stop. It focuses a whole row (`focus-ring`), the
/// first one by default: ↑ and ↓ go to the row before and after, Home and
/// End to the first and the last, Page Up and Page Down
/// [bookTablePageRows] rows back and forward, scrolling the row fully into
/// view; ← and → scroll the columns sideways by [bookTableHorizontalStep];
/// Enter (or a tap) opens S12 in the side panel, once at a time, and
/// closing it gives the focus back to the table on that row. The focused
/// row follows its transaction when rows come or go above it. Each row
/// reads the sentence of a `transaction-row` ([BookLabels.spokenSentence]).
///
/// For a member who may record, a checkbox column (Story 11.2) starts each
/// row: clicking it, or Space on the focused row, chooses the transaction and
/// puts the book in selection mode, which lasts while something is chosen.
/// A row with another member's private fund has its box off, but takes the
/// focus, and screen readers read why.
class BookTable extends ConsumerStatefulWidget {
  /// Creates the table of [view] under [header], keeping [padding] clear
  /// of the window edges.
  const new({
    super.key,
    required this.view,
    required this.header,
    required this.summary,
    this.padding = EdgeInsets.zero,
    this.empty,
    this.footer,
  });

  /// The first row of the card: the range and its totals.
  final Widget summary;

  /// What the card shows when [view] has no transaction.
  final Widget? empty;

  /// What shows under the card.
  final Widget? footer;

  /// The book of the range shown.
  final BookView view;

  /// What shows above the table.
  final Widget header;

  /// Space kept clear of the window edges.
  final EdgeInsets padding;

  @override
  ConsumerState<BookTable> createState() => _BookTableState();
}

class _BookTableState extends ConsumerState<BookTable> {
  final ScrollController _vertical = ScrollController();
  final LinkedScrollGroup _columns = LinkedScrollGroup();
  final FocusNode _tableFocus = FocusNode(debugLabel: 'BookTable');
  final Map<String, GlobalKey> _rowKeys = {};
  final GlobalKey _headingKey = GlobalKey(debugLabel: 'book-table-heading');
  List<BookEntry> _entries = const [];
  Map<String, int> _indexById = const {};

  /// What the list shows: a [BookDay] for the band of a day, then the index in
  /// [_entries] of each of its rows.
  List<Object> _items = const [];
  Map<String, int> _itemById = const {};
  String? get _accountId => widget.view.accountId;
  int _selected = 0;
  String? _selectedId;
  bool _focused = false;
  bool _opening = false;
  late final KeyboardHub _hub = ref.read(keyboardHubProvider);

  @override
  void initState() {
    super.initState();
    _tableFocus.addListener(_onFocusChange);
    _hub.registerTable(_tableFocus, _focusRowOf);
  }

  /// The selected row shows the focus only while the table itself has it,
  /// not while the search field or a chip of the header does.
  void _onFocusChange() {
    final focused = _tableFocus.hasPrimaryFocus;
    if (focused != _focused) setState(() => _focused = focused);
  }

  @override
  void dispose() {
    _hub.unregisterTable(_tableFocus);
    _tableFocus.removeListener(_onFocusChange);
    _vertical.dispose();
    _tableFocus.dispose();
    super.dispose();
  }

  /// The id of the transaction of each key of [_rowKeys], so that a key is
  /// looked up in one step ([bookRowIndexOfKey]).
  final Map<Key, String> _idByKey = {};

  GlobalKey _keyOf(String id) => _rowKeys.putIfAbsent(id, () {
    final key = GlobalKey();
    _idByKey[key] = id;
    return key;
  });

  /// Focuses row [index] (by its transaction, so it stays on it when rows
  /// come or go above it).
  void _select(int index) {
    _selected = index;
    _selectedId = _entries[index].transaction.id;
  }

  /// Moves the focus to the row of [id], once the ledger has brought it in
  /// (the row a record form just saved); `false` while the table is not the
  /// one on show.
  bool _focusRowOf(String id) {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return false;
    unawaited(_focusNewRow(id));
    return true;
  }

  Future<void> _focusNewRow(String id) async {
    for (var attempt = 0; attempt < 30 && mounted; attempt++) {
      final index = _indexById[id];
      if (index != null) {
        setState(() => _select(index));
        _tableFocus.requestFocus();
        await _reveal(index);
        return;
      }
      await WidgetsBinding.instance.endOfFrame;
    }
    if (mounted) _tableFocus.requestFocus();
  }

  Future<void> _open(int index) async {
    if (_opening || index < 0 || index >= _entries.length) return;
    _opening = true;
    setState(() => _select(index));
    final group = RowFocusGroup.maybeOf(context);
    final id = _entries[index].transaction.id;
    try {
      final result = await showTransactionDetail(
        context,
        transactionId: id,
        returnFocus: _tableFocus,
      );
      if (result == TransactionDetailResult.deleted) {
        // Once the table has dropped the row: the selection stays at its
        // place, so the next row, or the one before when it was the last
        // ([build]); no row left, the empty state.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _entries.isNotEmpty) {
            _tableFocus.requestFocus();
            unawaited(_reveal(_selected));
          } else {
            group?.focusAfterDelete(id, const []);
          }
        });
        WidgetsBinding.instance.scheduleFrame();
      }
    } finally {
      _opening = false;
    }
  }

  /// Chooses or unchooses row [index] for a bulk edit, unless the member may
  /// not or the row is off.
  bool _toggle(int index) {
    if (index < 0 || index >= _entries.length) return false;
    if (!ref.read(canSelectRowsProvider)) return false;
    final transaction = _entries[index].transaction;
    if (rowBlocked(transaction, ref.read(ledgerScopeProvider)?.uid)) {
      return false;
    }
    setState(() => _select(index));
    ref
        .read(rowSelectionProvider.notifier)
        .toggle(transaction.id, leaveWhenEmpty: true, accountId: _accountId);
    return true;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // Keys typed in the search field or on a chip of the header are theirs.
    if (!_tableFocus.hasPrimaryFocus || _entries.isEmpty) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    // Shift+Tab goes on to the action bar of the selection, which sits
    // after the table in the page but is the nearest control back.
    if (key == LogicalKeyboardKey.tab &&
        HardwareKeyboard.instance.isShiftPressed &&
        ref.read(rowSelectionProvider).activeIn(_accountId)) {
      return _hub.focusBatchBar()
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.space) {
      if (event is! KeyDownEvent) return KeyEventResult.ignored;
      return _toggle(_selected)
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) unawaited(_open(_selected));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      _columns.scrollBy(
        key == LogicalKeyboardKey.arrowLeft
            ? -bookTableHorizontalStep
            : bookTableHorizontalStep,
      );
      return KeyEventResult.handled;
    }
    final last = _entries.length - 1;
    final target = switch (key) {
      LogicalKeyboardKey.arrowDown => _selected + 1,
      LogicalKeyboardKey.arrowUp => _selected - 1,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => last,
      LogicalKeyboardKey.pageDown => _selected + bookTablePageRows,
      LogicalKeyboardKey.pageUp => _selected - bookTablePageRows,
      _ => null,
    };
    if (target == null) return KeyEventResult.ignored;
    setState(() => _select(target.clamp(0, last)));
    unawaited(_reveal(_selected));
    return KeyEventResult.handled;
  }

  /// Scrolls row [index] fully into view, under the heading row that stays
  /// on top, scrolling a page at a time until the lazy list has built it.
  Future<void> _reveal(int index) async {
    final id = _entries[index].transaction.id;
    for (var attempt = 0; attempt < 200 && mounted; attempt++) {
      final row = _rowKeys[id]?.currentContext?.findRenderObject();
      if (row is RenderBox && row.attached && _vertical.hasClients) {
        final position = _vertical.position;
        final viewport = RenderAbstractViewport.maybeOf(row) as RenderBox?;
        if (viewport == null) return;
        final top = row.localToGlobal(Offset.zero, ancestor: viewport).dy;
        final bottom = top + row.size.height;
        final pinned =
            (_headingKey.currentContext?.findRenderObject() as RenderBox?)
                ?.size
                .height ??
            0;
        final delta = bottom > viewport.size.height
            ? bottom - viewport.size.height
            : (top < pinned ? top - pinned : 0.0);
        if (delta != 0) {
          position.jumpTo(
            (position.pixels + delta).clamp(
              position.minScrollExtent,
              position.maxScrollExtent,
            ),
          );
        }
        return;
      }
      if (!_vertical.hasClients) return;
      final built = [
        for (final MapEntry(:key, :value) in _rowKeys.entries)
          if (value.currentContext != null && _indexById[key] != null)
            _indexById[key]!,
      ];
      final target = _indexById[id] ?? index;
      final position = _vertical.position;
      final step = position.viewportDimension * 0.8;
      final forward = built.isEmpty || target > built.reduce(math.max);
      final next = forward
          ? math.min(position.pixels + step, position.maxScrollExtent)
          : math.max(position.pixels - step, position.minScrollExtent);
      if (next == position.pixels) return;
      _vertical.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final labels = BookLabels(
      l10n: l10n,
      language: language,
      snapshot: ref.watch(bookSnapshotProvider),
      memberNames: ref.watch(memberNamesProvider).value,
      fundOwnerNames: ref.watch(fundOwnerNamesProvider).value,
    );
    final pendingIds = ref.watch(pendingIdsProvider);
    final review = ref.watch(syncReviewProvider);
    final today = ref.watch(appClockProvider)();
    final canSelect = ref.watch(canSelectRowsProvider);
    final chosen = canSelect
        ? ref.watch(
            rowSelectionProvider.select((state) => state.idsIn(_accountId)),
          )
        : const <String>{};
    final uid = ref.watch(ledgerScopeProvider)?.uid;
    final view = widget.view;
    final results = view.results;
    final days = results ?? view.days;
    _entries = [for (final day in days) ...day.entries];
    final items = <Object>[];
    final itemById = <String, int>{};
    var row = 0;
    for (final day in days) {
      items.add(day);
      for (final entry in day.entries) {
        itemById[entry.transaction.id] = items.length;
        items.add(row++);
      }
    }
    _items = items;
    _itemById = itemById;
    final showMonth = ledgerShowsMonth(view);
    _indexById = {
      for (final (index, entry) in _entries.indexed)
        entry.transaction.id: index,
    };
    // Forget the keys of rows that are gone.
    _rowKeys.removeWhere((id, key) {
      final gone = !_indexById.containsKey(id);
      if (gone) _idByKey.remove(key);
      return gone;
    });
    // The focused row follows its transaction; when it is gone, the row
    // now at its place.
    final kept = _indexById[_selectedId];
    _selected = kept ?? _selected.clamp(0, math.max(0, _entries.length - 1));
    // A selected row gone (deleted): the row now at its place is selected.
    if (kept == null && _selectedId != null && _entries.isNotEmpty) {
      _selectedId = _entries[_selected].transaction.id;
    }
    final caption = l10n.bookTableCaption(
      bookRangeText(l10n, language, view.filter.effectiveRange(view.range)),
    );
    const radius = Radius.circular(AppRadius.lg);
    final padding = widget.padding;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tableWidth = constraints.maxWidth - padding.horizontal;
        final room =
            tableWidth -
            bookTableAmountWidth -
            (canSelect ? bookTableCheckboxWidth : 0);
        final widths = _columnWidths(room);
        final scrolls =
            bookTableColumnMinWidths.fold<double>(0, (sum, w) => sum + w) >
            room;
        return Focus(
          focusNode: _tableFocus,
          onKeyEvent: _onKey,
          child: CustomScrollView(
            key: const ValueKey('book-table'),
            controller: _vertical,
            slivers: [
              SliverPadding(
                padding: padding.copyWith(
                  top: padding.top + AppSpacing.spaceSmMd,
                  bottom: AppSpacing.spaceSm,
                ),
                sliver: SliverToBoxAdapter(child: widget.header),
              ),
              SliverPadding(
                padding: padding.copyWith(
                  top: 0,
                  bottom: widget.footer == null
                      ? padding.bottom + AppSpacing.spaceXl
                      : 0,
                ),
                sliver: DecoratedSliver(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLowest,
                    borderRadius: const BorderRadius.all(radius),
                    border: Border.all(color: colors.outlineVariant),
                    boxShadow: context.appElevation.level1,
                  ),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      // The caption is for screen readers only.
                      SliverToBoxAdapter(
                        child: Semantics(
                          key: const ValueKey('book-table-caption'),
                          container: true,
                          label: caption,
                          // Screen readers skip a node without a size.
                          child: const SizedBox(width: 1, height: 1),
                        ),
                      ),
                      // The heading row stays on top while the rows scroll.
                      PinnedHeaderSliver(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: radius,
                          ),
                          child: KeyedSubtree(
                            key: _headingKey,
                            child: ColoredBox(
                              color: colors.surfaceContainerLowest,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  widget.summary,
                                  if (_entries.isNotEmpty)
                                    _HeadingRow(
                                      group: _columns,
                                      widths: widths,
                                      selectable: canSelect,
                                      scrolls: scrolls,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_entries.isEmpty)
                        SliverToBoxAdapter(
                          child: _empty(context, searched: results != null),
                        ),
                      SliverList.builder(
                        itemCount: _items.length,
                        findChildIndexCallback: (key) =>
                            bookRowIndexOfKey(key, _idByKey, _itemById),
                        itemBuilder: (context, place) {
                          final item = _items[place];
                          if (item is BookDay) {
                            return _band(
                              item,
                              language,
                              selectable: canSelect,
                              showMonth: showMonth,
                            );
                          }
                          final index = item as int;
                          final entry = _entries[index];
                          return _TableRow(
                            key: _keyOf(entry.transaction.id),
                            entry: entry,
                            labels: labels,
                            language: language,
                            pending: isEntryPending(entry, pendingIds),
                            sync: syncRowStateOf(review, entry),
                            today: today,
                            group: _columns,
                            widths: widths,
                            selectable: canSelect,
                            chosen: chosen.contains(entry.transaction.id),
                            blocked:
                                canSelect && rowBlocked(entry.transaction, uid),
                            onToggle: () => _toggle(index),
                            focused: _focused && index == _selected,
                            uid: uid,
                            scrolls: scrolls,
                            // The band of the next day has its own line.
                            last:
                                place == _items.length - 1 ||
                                _items[place + 1] is BookDay,
                            onTap: () => unawaited(_open(index)),
                          );
                        },
                      ),
                      const SliverToBoxAdapter(
                        child: SizedBox(height: AppSpacing.spaceSm),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.footer case final footer?)
                SliverPadding(
                  padding: padding.copyWith(
                    top: 0,
                    bottom: padding.bottom + AppSpacing.spaceXl,
                  ),
                  sliver: SliverToBoxAdapter(child: footer),
                ),
            ],
          ),
        );
      },
    );
  }

  /// What the card shows without a row; it takes the focus after the last
  /// row is deleted.
  Widget _empty(BuildContext context, {required bool searched}) {
    final empty = widget.empty;
    final child = searched || empty == null
        ? BookNoMatch(accountId: _accountId)
        : empty;
    final group = RowFocusGroup.maybeOf(context);
    return group == null
        ? child
        : Focus(focusNode: group.emptyFocus, child: child);
  }

  /// The band of [day], its tile over the checkboxes and its weekday over
  /// "Danh mục". It takes taps only: the table is one Tab stop.
  Widget _band(
    BookDay day,
    AppLanguage language, {
    required bool selectable,
    required bool showMonth,
  }) {
    final view = widget.view;
    const inset = (bookTableCheckboxWidth - DayGroupHeaderTokens.tileSize) / 2;
    return ExcludeFocus(
      key: ValueKey('book-table-day-${day.day.iso}'),
      child: DayGroupHeader(
        key: ValueKey('book-day-${day.day.iso}'),
        day: day.day,
        today: view.today,
        income: day.income,
        expense: day.expense,
        currency: view.currency,
        language: language,
        account: view.accountId != null,
        closingBalance: view.closingBalances[day.day],
        showMonth: showMonth,
        wide: true,
        padding: EdgeInsets.only(
          left: selectable ? inset : AppSpacing.spaceSmMd,
          right: AppSpacing.spaceSmMd,
        ),
        tileGap: selectable
            ? inset + AppSpacing.spaceSmMd
            : AppSpacing.spaceSmMd,
        onRecord: selectable
            ? (_) => unawaited(
                openRecordForm(
                  context,
                  kind: TransactionKind.expense,
                  date: day.day,
                  accountId: view.accountId,
                  returnFocus: _tableFocus,
                ),
              )
            : null,
      ),
    );
  }
}

/// The place of the row with [key] in the table now: the transaction of the
/// key ([idByKey]) looked up in [indexById]; `null` when the key is not a
/// row's or its row is gone. A hash lookup, so the list finds each of its
/// rows in one step when rows come, go or move.
@visibleForTesting
int? bookRowIndexOfKey(
  Key key,
  Map<Key, String> idByKey,
  Map<String, int> indexById,
) {
  final id = idByKey[key];
  return id == null ? null : indexById[id];
}

/// The widths of the columns that scroll sideways when [available] is
/// left for them: their smallest widths, scaled up when there is more.
List<double> _columnWidths(double available) {
  final total = bookTableColumnMinWidths.fold<double>(0, (sum, w) => sum + w);
  final factor = math.max(1, available / total);
  return [for (final width in bookTableColumnMinWidths) width * factor];
}

/// One row of the table: the cells that scroll sideways (with [group])
/// and the amount cell on the right edge.
class _LinkedRow extends StatefulWidget {
  const new({
    super.key,
    required this.group,
    required this.cells,
    required this.amount,
    this.leading,
    this.scrollbar = false,
    this.scrolls = false,
  });

  /// Whether the cells are wider than their room: a line then parts them from
  /// the amount.
  final bool scrolls;

  final LinkedScrollGroup group;
  final List<Widget> cells;
  final Widget amount;

  /// A cell that stays at the start while the others scroll sideways.
  final Widget? leading;
  final bool scrollbar;

  @override
  State<_LinkedRow> createState() => _LinkedRowState();
}

class _LinkedRowState extends State<_LinkedRow> {
  late final ScrollController _controller = widget.group.attach();

  @override
  void dispose() {
    widget.group.detach(_controller);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    Widget cells = SingleChildScrollView(
      controller: _controller,
      scrollDirection: Axis.horizontal,
      // The row's height is the tight one the IntrinsicHeight below gives.
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: widget.cells,
      ),
    );
    if (widget.scrollbar) {
      cells = Scrollbar(
        controller: _controller,
        thumbVisibility: true,
        child: Padding(
          // Room for the scroll bar under the headings.
          padding: const EdgeInsets.only(bottom: AppSpacing.spaceSmMd),
          child: cells,
        ),
      );
    }
    // The one IntrinsicHeight of a row: the cells, the leading cell and the
    // amount cell share the height of the tallest.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?widget.leading,
          Expanded(
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context)
                  .copyWith(scrollbars: false),
              child: cells,
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              border: !widget.scrolls
                  ? null
                  : BorderDirectional(
                      start: BorderSide(color: colors.outlineVariant),
                    ),
            ),
            child: SizedBox(width: bookTableAmountWidth, child: widget.amount),
          ),
        ],
      ),
    );
  }
}

/// A cell of [width] with the table's cell padding.
Widget _cell(double width, Widget child) => SizedBox(
  width: width,
  child: Padding(
    padding: const EdgeInsets.all(AppSpacing.spaceSmMd),
    child: child,
  ),
);

/// The heading row: `surface-container-low`, `label-md`, each cell a
/// heading.
class _HeadingRow extends StatelessWidget {
  const new({
    required this.group,
    required this.widths,
    required this.selectable,
    required this.scrolls,
  });

  final bool scrolls;

  final LinkedScrollGroup group;
  final List<double> widths;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final style = AppTypography.labelMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    Widget heading(String text, {TextAlign? align}) => Semantics(
      header: true,
      child: Text(text, style: style, textAlign: align),
    );
    final titles = [
      l10n.recordCategoryLabel,
      l10n.recordAccountLabel,
      l10n.recordNoteLabel,
    ];
    return ColoredBox(
      color: colors.surfaceContainerLow,
      child: _LinkedRow(
        key: const ValueKey('book-table-heading'),
        group: group,
        leading: selectable
            ? const SizedBox(width: bookTableCheckboxWidth)
            : null,
        scrollbar: scrolls,
        scrolls: scrolls,
        cells: [
          for (final (index, title) in titles.indexed)
            _cell(widths[index], heading(title)),
        ],
        amount: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceSmMd),
          child: heading(l10n.bookColumnAmount, align: TextAlign.end),
        ),
      ),
    );
  }
}

/// One transaction of the table, at least [bookTableRowMinHeight] tall,
/// with a hairline under it unless it is the [last].
class _TableRow extends StatelessWidget {
  const new({
    super.key,
    required this.entry,
    required this.labels,
    required this.language,
    required this.pending,
    required this.sync,
    required this.today,
    required this.group,
    required this.widths,
    required this.selectable,
    required this.chosen,
    required this.blocked,
    required this.onToggle,
    required this.focused,
    required this.last,
    required this.uid,
    required this.scrolls,
    required this.onTap,
  });

  final BookEntry entry;
  final BookLabels labels;
  final AppLanguage language;
  final bool pending;
  final SyncRowState sync;
  final DateTime today;
  final LinkedScrollGroup group;
  final List<double> widths;

  /// Whether the checkbox column shows.
  final bool selectable;

  /// Whether the row is chosen for a bulk edit.
  final bool chosen;

  /// Whether the row cannot be chosen (another member's private fund).
  final bool blocked;
  final VoidCallback onToggle;
  final bool focused;
  final bool last;

  /// The signed-in user: the name of another member shows on their rows.
  final String? uid;
  final bool scrolls;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = labels.l10n;
    final colors = context.appColors;
    final transaction = entry.transaction;
    final style = AppTypography.bodyMd.copyWith(color: colors.onSurface);
    final day = transaction.occurredOn;
    final parent = labels.rowParentOf(transaction);
    final account = switch (transaction) {
      final Transfer transfer => labels.sidesOf(transfer),
      _ => labels.accountOf(transaction)!,
    };
    final muted = AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant);
    final creator = transaction.createdBy == uid
        ? null
        : labels.memberName(transaction.createdBy);
    final notes = <Widget>[
      if (pending) PendingSyncPill(l10n.bookPendingSync),
      if (sync.any) SyncRowNotice(state: sync),
      if (showsMemberFundBadge(transaction)) const PrivateFundBadge(),
      for (final tag in labels.rowTagsOf(transaction)) RowTag(tag),
      if (labels.eventOf(transaction) case final event?) EventChip(event),
      if (creator != null)
        Text(
          creator,
          style: AppTypography.bodySm.copyWith(color: colors.onSurfaceVariant),
        ),
    ];
    final cells = [
      _cell(
        widths[0],
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: labels.rowTitleOf(transaction),
                    style: AppTypography.labelLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                  if (parent != null)
                    TextSpan(text: '$bookMetaSeparator$parent', style: muted),
                ],
              ),
              style: style,
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              Wrap(
                spacing: AppSpacing.spaceSm,
                runSpacing: AppSpacing.spaceXs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: notes,
              ),
            ],
          ],
        ),
      ),
      _cell(widths[1], Text(account, style: style)),
      _cell(
        widths[2],
        Text(
          transaction.note.trim(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: muted,
        ),
      ),
    ];
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final spoken = labels.spokenSentence(
      entry,
      moment: dayAndTimeText(
        context,
        l10n,
        language,
        day: day,
        moment: transaction.occurredAt,
        today: today,
      ),
      pending: pending,
      notice: sync.text(l10n),
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selectable ? chosen : null,
        label: selectable && blocked
            ? '$spoken. ${blockedReasonText(l10n, labels, transaction)}'
            : spoken,
        onTap: onTap,
        customSemanticsActions: {
          if (selectable && !blocked)
            CustomSemanticsAction(label: l10n.bookRowCheckbox): onToggle,
        },
        excludeSemantics: true,
        child: FocusRing(
          focused: focused,
          borderRadius: radius,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              canRequestFocus: false,
              onTap: onTap,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: chosen ? colors.surfaceContainer : null,
                  border: Border(
                    left: sync.rejected
                        ? BorderSide(
                            color: colors.error,
                            width: syncRejectedEdgeWidth,
                          )
                        : BorderSide.none,
                    bottom: last
                        ? BorderSide.none
                        : BorderSide(color: colors.outlineVariant),
                  ),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: bookTableRowMinHeight,
                  ),
                  child: _LinkedRow(
                    group: group,
                    scrolls: scrolls,
                    cells: cells,
                    leading: selectable
                        ? GestureDetector(
                            key: ValueKey('book-table-check-${transaction.id}'),
                            behavior: HitTestBehavior.opaque,
                            onTap: blocked ? null : onToggle,
                            child: SizedBox(
                              width: bookTableCheckboxWidth,
                              child: Center(
                                child: RowCheckbox(
                                  selected: chosen,
                                  enabled: !blocked,
                                ),
                              ),
                            ),
                          )
                        : null,
                    amount: Padding(
                      padding: const EdgeInsets.all(AppSpacing.spaceSmMd),
                      child: Align(
                        alignment: AlignmentDirectional.topEnd,
                        child: BookAmount(
                          entry: entry,
                          language: language,
                          style: AppTypography.labelLg,
                        ),
                      ),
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
