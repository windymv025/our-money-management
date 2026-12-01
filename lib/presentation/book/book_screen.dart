import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The content of the book tab, for `DestinationPage(body:)`.
Widget bookBody(BuildContext context, EdgeInsets padding) =>
    RowFocusGroup(child: BookBody(padding: padding));

/// The book of the current household, current period only (FR-25).
///
/// On compact and medium windows it is S13 "Sổ › Ngày": one scroll view
/// with the [PeriodCard] of the current period (its totals are those of
/// the days), then for each day a [DayGroupHeader] and the
/// [TransactionRow]s of the day, built lazily as they scroll into view. On
/// expanded windows it is S14, the [BookTable].
///
/// - While the household or the ledger has its first load: the
///   [BookSkeleton], never a progress ring.
/// - A period without transactions: the Period card at 0 and "Kỳ này chưa
///   có Giao dịch", with "Ghi Giao dịch" (S11) for a member who may record
///   transactions.
/// - No household, or one that cannot be read: the book's own empty state.
///
/// No pull to refresh, no swipe to delete. Everything comes from the
/// household's single ledger ([bookViewProvider]), never a query of its
/// own.
///
/// Inside a [RowFocusGroup], a row deleted from its details gives the
/// focus to the next row shown (across days), the one before when it was
/// the last, or the empty state of the period.
class BookBody extends ConsumerWidget {
  /// Creates the book, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    final periodCard = PeriodCard(
      period: view.period,
      currency: view.currency,
      language: language,
      income: view.income,
      expense: view.expense,
    );
    final rowFocus = RowFocusGroup.maybeOf(context)
      ?..order = [
        for (final day in view.days)
          for (final entry in day.entries) entry.transaction.id,
      ];
    if (view.days.isEmpty) {
      final empty = BookEmptyPeriod(household: current);
      return SingleChildScrollView(
        padding: scrollPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            periodCard,
            if (rowFocus == null)
              empty
            else
              Focus(focusNode: rowFocus.emptyFocus, child: empty),
          ],
        ),
      );
    }
    if (windowClassOf(context) == WindowClass.expanded) {
      return BookTable(view: view, periodCard: periodCard, padding: padding);
    }
    final items = <Object>[
      for (final day in view.days) ...[day, ...day.entries],
    ];
    // Where each keyed item is now, so a row keeps its element (and the
    // focus it gets back from S12) when rows come or go above it.
    final indexByKey = <Key, int>{
      for (final (index, item) in items.indexed)
        switch (item) {
          final BookDay day => ValueKey('book-day-${day.day.iso}'),
          final BookEntry entry => ValueKey('book-row-${entry.transaction.id}'),
          _ => ValueKey(index),
        }: index,
    };
    final today = todayOf(ref);
    return CustomScrollView(
      key: const ValueKey('book-list'),
      slivers: [
        SliverPadding(
          padding: scrollPadding.copyWith(bottom: 0),
          sliver: SliverToBoxAdapter(child: periodCard),
        ),
        SliverPadding(
          padding: scrollPadding.copyWith(top: 0),
          sliver: SliverList.builder(
            itemCount: items.length,
            findChildIndexCallback: (key) => indexByKey[key],
            itemBuilder: (context, index) => switch (items[index]) {
              final BookDay day => Padding(
                key: ValueKey('book-day-${day.day.iso}'),
                padding: const EdgeInsets.only(
                  top: AppSpacing.spaceLg,
                  bottom: AppSpacing.spaceSm,
                ),
                child: DayGroupHeader(
                  day: day.day,
                  today: today,
                  income: day.income,
                  expense: day.expense,
                  currency: view.currency,
                  language: language,
                ),
              ),
              final BookEntry entry => Padding(
                key: ValueKey('book-row-${entry.transaction.id}'),
                padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
                child: TransactionRow(
                  entry: entry,
                  moment: TransactionRowMoment.time,
                ),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
        ),
      ],
    );
  }
}

/// "Kỳ này chưa có Giao dịch" under the Period card of an empty period,
/// with "Ghi Giao dịch" (S11, an expense) for a member of [household] who
/// may record transactions.
class BookEmptyPeriod extends StatefulWidget {
  /// Creates the empty state of [household]'s period.
  const new({super.key, required this.household});

  /// The household shown.
  final CurrentHousehold household;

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
      title: l10n.bookEmptyPeriodTitle,
      body: l10n.bookEmptyPeriodBody,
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
