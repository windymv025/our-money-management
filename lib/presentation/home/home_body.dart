import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/home/announcement_banner.dart';
import 'package:our_money/presentation/home/home_balances.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/home/quick_record.dart';
import 'package:our_money/presentation/home/template_row.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/nutrition/meals_today_card.dart';
import 'package:our_money/presentation/proposals/proposal_banner.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Minimum height of [SyncReviewRow] (a touch target).
const double syncReviewRowMinHeight = 48;

/// Home's row "N thay đổi cần xem lại" (Story 3.12): the `error_outline`
/// icon in `error`, the count, and an arrow; a tap opens the review screen
/// ([AppRoutes.syncReview]).
class SyncReviewRow extends StatelessWidget {
  /// Creates the row of [count] changes.
  const new({super.key, required this.count});

  /// How many changes need a look.
  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('home-sync-review'),
            borderRadius: radius,
            onTap: () => unawaited(context.push<void>(AppRoutes.syncReview)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: syncReviewRowMinHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceSm,
                  vertical: AppSpacing.spaceXs,
                ),
                child: Row(
                  children: [
                    Icon(Symbols.error_rounded, color: colors.error),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Expanded(
                      child: Text(
                        l10n.syncReviewCount(count),
                        style: AppTypography.labelLg.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    ExcludeSemantics(
                      child: Icon(
                        Symbols.chevron_right_rounded,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The content of Home, for `DestinationPage(body:)`.
Widget homeBody(BuildContext context, EdgeInsets padding) =>
    HomeBody(padding: padding);

/// Home of the current household: the [PeriodCard] (its first line "Kỳ này
/// · …" is its heading), the [AnnouncementBanner] when OurMoney has an
/// announcement (Story 12.9), "Ghi
/// nhanh" (the [QuickRecordPanel], only for a member who may record
/// transactions), the templates, "Giao dịch gần đây" (the five newest
/// rows of the book), then "Số dư" (Story 4.15). On an expanded window with
/// 960 or more of content, two columns 7 : 5: the first four on the left,
/// "Số dư" on the right. Above them, the sync status: a
/// [PendingSyncPill] "N Giao dịch chờ đồng bộ" while changes of this
/// household wait to sync, and nothing at 0, while the count loads or when
/// it cannot be read (UX-DR384). While the long-unsynced warning shows
/// ([staleSyncWarningProvider], Safari on
/// an iPhone), the warning band says it instead, so the line is hidden.
/// Right after it (with the warning too), while changes of this household
/// need a look ([syncReviewProvider], Story 3.12), the row "N thay đổi cần
/// xem lại" ([SyncReviewRow]) opens the review screen.
///
/// "Số dư" shows one row per account group, collapsed by default, then the
/// "Tổng" line and "Xem Tài khoản tiền" ([HomeBalances]: no hidden section,
/// its own collapsed state; a tap on a card opens its details, S26 below
/// Home) once a live account that is not hidden exists. Until
/// then it is the "Chưa có Tài khoản tiền" empty state: the owner gets
/// "Tạo Tài khoản tiền" (to the money accounts screen), the other members
/// "Chủ hộ chưa tạo Tài khoản tiền"; while the ledger loads, the block is
/// left empty. The Period card shows the income and expense of the current
/// period without transfers ([incomeExpenseTotals]; 0 until the ledger
/// has loaded). While the household loads there is a progress ring; when there
/// is none or it cannot be read ([shownHouseholdOf]), Home's own empty
/// state.
class HomeBody extends ConsumerWidget {
  /// Creates Home's content, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(currentHouseholdProvider);
    if (household.isLoading) {
      return Padding(
        padding: padding,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final current = shownHouseholdOf(household);
    if (current == null) {
      return EmptyState(
        icon: AppDestination.home.icon,
        title: AppDestination.home.emptyTitle(l10n),
        body: AppDestination.home.emptyBody(l10n),
        padding: padding,
      );
    }
    final language = ref.watch(appLanguageProvider);
    final today = ref.watch(appClockProvider)();
    final period = currentPeriod(
      startDay: current.periodStartDay,
      today: today,
    );
    final pending = ref.watch(
      pendingChangesProvider.select(
        (changes) => changes.value?.of(current.id) ?? 0,
      ),
    );
    final warned = ref.watch(
      staleSyncWarningProvider.select((warning) => warning != null),
    );
    final toReview = ref.watch(
      syncReviewProvider.select((review) => review.count),
    );
    final ledgerState = ref.watch(ledgerStateProvider);
    final ledger = ledgerState.value;
    // No state yet, or a ledger still on its first load.
    final ledgerLoading = isLedgerLoading(ledgerState);
    final layout = ledger == null
        ? null
        : accountLayout(
            ledger.snapshot,
            current.mainCurrency,
            goldTypes: ref.watch(goldTypesByCodeProvider),
          );
    final totals = ledger == null || !ledger.loaded
        ? (income: 0, expense: 0)
        : incomeExpenseTotals(
            ledger.snapshot,
            from: _dayOf(period.start),
            to: _dayOf(period.end),
            mainCurrency: current.mainCurrency,
          );
    final left = <Widget>[
      PeriodCard(
        period: period,
        currency: current.mainCurrency,
        language: language,
        income: totals.income,
        expense: totals.expense,
      ),
      // "Hôm nay ăn gì" while Ăn uống is on and has a profile (Story 21.7).
      const MealsTodayCard(),
      // Below the Period card: the proposals waiting (Story 14.4), then the
      // announcement, above "Ghi nhanh" (Story 12.9, UX-DR448).
      const ProposalBanner(),
      const AnnouncementBanner(),
      if (current.can(HouseholdPermission.recordTransactions)) ...[
        const SizedBox(height: _sectionGap),
        _SectionHeading(l10n.homeQuickRecordHeading),
        const SizedBox(height: AppSpacing.spaceSm),
        const QuickRecordPanel(),
        const SizedBox(height: _sectionGap),
        const HomeTemplates(),
      ],
      const SizedBox(height: _sectionGap),
      _RecentTransactions(loading: ledgerLoading),
    ];
    Widget balances({required bool wide}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeading(l10n.homeBalancesHeading),
        const SizedBox(height: AppSpacing.spaceSm),
        if (layout != null && layout.hasVisibleAccounts)
          HomeBalances(
            layout: layout,
            language: language,
            wide: wide,
            onTapAccount: (entry) => context.go(
              AppRoutes.accountDetail(AppDestination.home, entry.account.id),
            ),
          )
        else if (ledgerLoading)
          // Still loading: nothing rather than an empty state that the
          // first load may contradict.
          const SizedBox(height: AppSpacing.spaceLg)
        else
          _NoMoneyAccounts(
            canCreate: current.can(
              HouseholdPermission.manageAccountsAndCategories,
            ),
          ),
      ],
    );
    final top = <Widget>[
      if (pending > 0 && !warned) ...[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: PendingSyncPill(l10n.homePendingSyncCount(pending)),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
      ],
      if (toReview > 0) ...[
        SyncReviewRow(count: toReview),
        const SizedBox(height: AppSpacing.spaceSm),
      ],
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final windowClass = windowClassOf(context);
        final contentWidth = constraints.maxWidth - padding.horizontal;
        final rightWidth =
            (contentWidth - AppSpacing.spaceLg) *
            homeRightColumnFlex /
            (homeLeftColumnFlex + homeRightColumnFlex);
        // The content area counts with its margins: at 1280 the area right
        // of the sidebar is 992, though the columns have 928.
        final twoColumns =
            windowClass == WindowClass.expanded &&
            contentWidth + 2 * windowClass.margin >= homeTwoColumnsFromWidth &&
            rightWidth >= homeRightColumnMinWidth;
        return SingleChildScrollView(
          padding: padding.copyWith(
            top: padding.top + AppSpacing.spaceSmMd,
            bottom: padding.bottom + AppSpacing.spaceXl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...top,
              if (twoColumns)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: homeLeftColumnFlex,
                      child: Column(
                        key: const ValueKey('home-left-column'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: left,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceLg),
                    Expanded(
                      flex: homeRightColumnFlex,
                      child: KeyedSubtree(
                        key: const ValueKey('home-right-column'),
                        child: balances(wide: true),
                      ),
                    ),
                  ],
                )
              else ...[
                ...left,
                const SizedBox(height: _sectionGap),
                balances(wide: false),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// The space between Home sections (DESIGN `page-layout` `sectionGap`).
const double _sectionGap = AppSpacing.spaceMd;

/// "Giao dịch gần đây" (UX-DR124): the heading with "Xem tất cả trong Sổ"
/// (to the book tab) next to it, then the [homeRecentCount] newest rows
/// ([TransactionRow], the time written as "Hôm nay, 10:15" or the day and
/// the time), each opening S12. While the ledger has its first load
/// ([loading]), three skeleton rows; once loaded without any transaction,
/// "Chưa có Giao dịch nào." and no "Xem tất cả". A row deleted from its
/// details gives the focus to the next row, the one before when it was the
/// last, or "Chưa có Giao dịch nào." ([RowFocusGroup]).
class _RecentTransactions extends StatelessWidget {
  const new({required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context) =>
      RowFocusGroup(child: _RecentTransactionsList(loading: loading));
}

class _RecentTransactionsList extends ConsumerWidget {
  const new({required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final entries = ref.watch(recentEntriesProvider) ?? const <BookEntry>[];
    final rowFocus = RowFocusGroup.maybeOf(context)
      ?..order = [for (final entry in entries) entry.transaction.id];
    final Widget content;
    if (loading) {
      content = const BookSkeleton.rows(rowCount: 3);
    } else if (entries.isEmpty) {
      content = Focus(
        focusNode: rowFocus?.emptyFocus,
        child: Text(
          l10n.homeRecentEmpty,
          key: const ValueKey('home-recent-empty'),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
      );
    } else {
      // One block without a day heading (the rows are of several days).
      content = DayGroup(
        rows: [
          for (final entry in entries)
            TransactionRow(
              key: ValueKey('home-recent-${entry.transaction.id}'),
              entry: entry,
              moment: TransactionRowMoment.dayAndTime,
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.spaceSm,
          children: [
            _SectionHeading(l10n.homeRecentHeading),
            if (!loading && entries.isNotEmpty)
              TextButton.icon(
                key: const ValueKey('home-recent-see-all'),
                onPressed: () => context.go(AppRoutes.book),
                icon: const Icon(Symbols.arrow_forward_rounded),
                iconAlignment: IconAlignment.end,
                label: Text(l10n.homeRecentSeeAll),
              ),
          ],
        ),
        content,
      ],
    );
  }
}

/// A Home section heading (DESIGN `group-title`, Calm Layers).
class _SectionHeading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppTypography.groupTitle.copyWith(
        color: context.appColors.groupTitle,
      ),
    ),
  );
}

/// "Chưa có Tài khoản tiền", with the button to create one for a member who
/// manages money accounts (the owner, FR-5) and a sentence for the others.
class _NoMoneyAccounts extends StatelessWidget {
  const new({required this.canCreate});

  final bool canCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      icon: AppDestination.accounts.icon,
      title: l10n.emptyMoneyAccountsTitle,
      body: canCreate
          ? l10n.homeNoMoneyAccountsOwnerBody
          : l10n.homeNoMoneyAccountsOthersBody,
      action: canCreate
          ? FilledButton(
              onPressed: () => context.go(AppDestination.accounts.path),
              child: Text(l10n.homeCreateMoneyAccount),
            )
          : null,
    );
  }
}

/// The calendar day of [day], a UTC midnight of a [Period].
CalendarDay _dayOf(DateTime day) => CalendarDay(day.year, day.month, day.day);
