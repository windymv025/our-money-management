import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart'
    show KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/book_filter_bar.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/sync/sync_row_notice.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The smallest widths of the columns that scroll sideways, in order: Ngày,
/// Loại, Danh mục, Tài khoản tiền, Ghi chú, Người tạo. Wider tables share
/// the extra width out in the same proportions.
const List<double> bookTableColumnMinWidths = [104, 152, 170, 200, 200, 120];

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

/// S14 `book-table` (expanded windows, FR-25): the [header] (the selector
/// of the range, the search and filters, the Period card or the account
/// card), then a `surface-container-lowest` card (`rounded.md`, `level-1`)
/// holding the caption ("Giao dịch · 05/11/2026 – 04/12/2026 · mới nhất
/// trước"), the heading row (`surface-container-low`, `label-md`, each
/// cell a heading) and one row per transaction of [view], newest first,
/// built lazily: the rows of its results ([BookView.results]) while it is
/// searched or filtered, with the [BookResultsStrip] at the foot of the
/// card; without results, "Không có Giao dịch khớp." ([BookNoMatch])
/// instead of the card.
///
/// The columns are Ngày (by `occurredOn`), Loại (with the `pending-pill`
/// and the `row-tag`s under it), Danh mục ("—" for a transfer), Tài khoản
/// tiền ("Nguồn → Đích" for a transfer), Ghi chú (one line), Người tạo and
/// Số tiền (with the fee line). Every column but "Số tiền" scrolls
/// sideways together when the table is narrower than they are, with a
/// scroll bar under the heading row; "Số tiền" stays on the right edge.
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
class BookTable extends ConsumerStatefulWidget {
  /// Creates the table of [view] under [header], keeping [padding] clear
  /// of the window edges.
  const new({
    super.key,
    required this.view,
    required this.header,
    this.padding = EdgeInsets.zero,
  });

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
  List<BookEntry> _entries = const [];
  Map<String, int> _indexById = const {};
  int _selected = 0;
  String? _selectedId;
  bool _focused = false;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _tableFocus.addListener(_onFocusChange);
  }

  /// The selected row shows the focus only while the table itself has it,
  /// not while the search field or a chip of the header does.
  void _onFocusChange() {
    final focused = _tableFocus.hasPrimaryFocus;
    if (focused != _focused) setState(() => _focused = focused);
  }

  @override
  void dispose() {
    _tableFocus.removeListener(_onFocusChange);
    _vertical.dispose();
    _tableFocus.dispose();
    super.dispose();
  }

  GlobalKey _keyOf(String id) => _rowKeys.putIfAbsent(id, GlobalKey.new);

  /// Focuses row [index] (by its transaction, so it stays on it when rows
  /// come or go above it).
  void _select(int index) {
    _selected = index;
    _selectedId = _entries[index].transaction.id;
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

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // Keys typed in the search field or on a chip of the header are theirs.
    if (!_tableFocus.hasPrimaryFocus || _entries.isEmpty) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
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

  /// Scrolls row [index] fully into view, scrolling a page at a time
  /// until the lazy list has built it.
  Future<void> _reveal(int index) async {
    final id = _entries[index].transaction.id;
    for (var attempt = 0; attempt < 200 && mounted; attempt++) {
      final row = _rowKeys[id]?.currentContext?.findRenderObject();
      if (row != null && _vertical.hasClients) {
        final position = _vertical.position;
        await position.ensureVisible(
          row,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
        if (!row.attached) return;
        await position.ensureVisible(
          row,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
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
    final view = widget.view;
    final results = view.results;
    _entries = [for (final day in results ?? view.days) ...day.entries];
    _indexById = {
      for (final (index, entry) in _entries.indexed)
        entry.transaction.id: index,
    };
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
    const radius = Radius.circular(AppRadius.md);
    final padding = widget.padding;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tableWidth = constraints.maxWidth - padding.horizontal;
        final widths = _columnWidths(tableWidth - bookTableAmountWidth);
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
                  bottom: AppSpacing.spaceLg,
                ),
                sliver: SliverToBoxAdapter(child: widget.header),
              ),
              if (results != null && results.isEmpty)
                SliverPadding(
                  padding: padding.copyWith(
                    top: 0,
                    bottom: padding.bottom + AppSpacing.spaceXl,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        BookResultsStrip(view: view, language: language),
                        switch (RowFocusGroup.maybeOf(context)) {
                          final group? => Focus(
                            focusNode: group.emptyFocus,
                            child: const BookNoMatch(),
                          ),
                          null => const BookNoMatch(),
                        },
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: padding.copyWith(
                    top: 0,
                    bottom: padding.bottom + AppSpacing.spaceXl,
                  ),
                  sliver: DecoratedSliver(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      borderRadius: const BorderRadius.all(radius),
                      boxShadow: context.appElevation.level1,
                    ),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(
                                  AppSpacing.spaceMd,
                                ),
                                child: Text(
                                  caption,
                                  style: AppTypography.bodySm.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              _HeadingRow(group: _columns, widths: widths),
                            ],
                          ),
                        ),
                        SliverList.builder(
                          itemCount: _entries.length,
                          findChildIndexCallback: (key) {
                            for (final MapEntry(key: id, :value)
                                in _rowKeys.entries) {
                              if (value == key) return _indexById[id];
                            }
                            return null;
                          },
                          itemBuilder: (context, index) {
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
                              focused: _focused && index == _selected,
                              last: index == _entries.length - 1,
                              onTap: () => unawaited(_open(index)),
                            );
                          },
                        ),
                        const SliverToBoxAdapter(
                          child: SizedBox(height: AppSpacing.spaceSm),
                        ),
                        if (results != null)
                          SliverToBoxAdapter(
                            child: BookResultsStrip(
                              view: view,
                              language: language,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The strip "Tổng của kết quả" at the foot of the book table while the
/// book is searched or filtered (`surface-container-low`, a hairline on
/// top, `label-lg`): "N Giao dịch khớp · Thu +… · Chi −… · Còn lại …",
/// then the two scope lines of the totals.
class BookResultsStrip extends StatelessWidget {
  /// Creates the strip of the results of [view].
  const new({super.key, required this.view, required this.language});

  /// The book shown, with its results.
  final BookView view;

  /// The language of the numbers.
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final currency = view.currency;
    final income = view.resultIncome;
    final expense = view.resultExpense;
    final label = AppTypography.labelLg.copyWith(color: colors.onSurface);
    final caption = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final separator = ExcludeSemantics(
      child: Text('·', style: label.copyWith(color: colors.onSurfaceVariant)),
    );
    Widget part(String name, Money figure, AmountTone tone) => MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(name, style: label),
          const SizedBox(width: AppSpacing.spaceXs),
          MoneyText(
            figure,
            language: language,
            tone: tone,
            style: AppTypography.labelLg,
            semanticsLabel: spokenMoney(l10n, language, figure),
          ),
        ],
      ),
    );
    const radius = Radius.circular(AppRadius.md);
    return Semantics(
      key: const ValueKey('book-table-results'),
      container: true,
      explicitChildNodes: true,
      label: l10n.bookResultsTitle,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          border: Border(top: BorderSide(color: colors.outlineVariant)),
          borderRadius: const BorderRadius.vertical(bottom: radius),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppSpacing.spaceSm,
                runSpacing: AppSpacing.spaceXs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l10n.bookFilterMatchCount(view.resultCount),
                    style: label,
                  ),
                  separator,
                  part(
                    l10n.homePeriodIncome,
                    Money(income, currency),
                    AmountTone.income,
                  ),
                  separator,
                  part(
                    l10n.homePeriodExpense,
                    Money(expense, currency),
                    AmountTone.expense,
                  ),
                  separator,
                  part(
                    l10n.bookRemaining,
                    Money(income - expense, currency),
                    AmountTone.neutral,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              Text(l10n.homePeriodScopeTransfers, style: caption),
              Text(l10n.homePeriodScopePrivateFunds, style: caption),
            ],
          ),
        ),
      ),
    );
  }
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
    this.scrollbar = false,
  });

  final LinkedScrollGroup group;
  final List<Widget> cells;
  final Widget amount;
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
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: widget.cells,
        ),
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
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context)
                  .copyWith(scrollbars: false),
              child: cells,
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              border: BorderDirectional(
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
  const new({required this.group, required this.widths});

  final LinkedScrollGroup group;
  final List<double> widths;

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
      l10n.bookColumnDate,
      l10n.transactionDetailKind,
      l10n.recordCategoryLabel,
      l10n.recordAccountLabel,
      l10n.recordNoteLabel,
      l10n.transactionDetailCreatedBy,
    ];
    return ColoredBox(
      color: colors.surfaceContainerLow,
      child: _LinkedRow(
        key: const ValueKey('book-table-heading'),
        group: group,
        scrollbar: true,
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
    required this.focused,
    required this.last,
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
  final bool focused;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = labels.l10n;
    final colors = context.appColors;
    final transaction = entry.transaction;
    final style = AppTypography.bodyMd.copyWith(color: colors.onSurface);
    final day = transaction.occurredOn;
    final category = labels.categoryOf(transaction);
    final account = switch (transaction) {
      final Transfer transfer => labels.sidesOf(transfer),
      _ => labels.accountOf(transaction)!,
    };
    final cells = [
      _cell(
        widths[0],
        Text(formatDay(day.year, day.month, day.day, language), style: style),
      ),
      _cell(
        widths[1],
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(labels.kindOf(transaction), style: style),
            if (pending) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              PendingSyncPill(l10n.bookPendingSync),
            ],
            if (sync.any) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              SyncRowNotice(state: sync),
            ],
            if (showsMemberFundBadge(transaction)) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              const PrivateFundBadge(),
            ],
            for (final tag in labels.rowTagsOf(transaction)) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              RowTag(tag),
            ],
          ],
        ),
      ),
      _cell(
        widths[2],
        category == null
            ? Semantics(
                label: l10n.bookNoCategory,
                child: ExcludeSemantics(
                  child: Text(bookTableNoValue, style: style),
                ),
              )
            : Text(category, style: style),
      ),
      _cell(widths[3], Text(account, style: style)),
      _cell(
        widths[4],
        Text(
          transaction.note.trim(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
      _cell(
        widths[5],
        Text(labels.memberName(transaction.createdBy) ?? '', style: style),
      ),
    ];
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: labels.spokenSentence(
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
        ),
        onTap: onTap,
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
                    cells: cells,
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
