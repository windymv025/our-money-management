import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/installments/installment_use_cases.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/reports/account_detail.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart';
import 'package:our_money/presentation/accounts/account_type_labels.dart';
import 'package:our_money/presentation/accounts/accounts_providers.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/gold/gold_detail_head.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/installments/installment_actions.dart';
import 'package:our_money/presentation/installments/installment_widgets.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Diameter of the type icon in the header of S26.
const double _headerIconSize = 32;

/// Minimum height of a period or year row of S26 (a touch target).
const double accountDetailRowMinHeight = 48;

/// How S26 groups the account's transactions.
enum AccountDetailMode {
  /// One period, day by day.
  day,

  /// One year, period by period.
  month,

  /// Every year.
  year,
}

/// S26 (FR-7), the details of money account [accountId], below [tab]:
/// below the Accounts tab (S24, [AppDestination.accounts]) or Home
/// ([AppDestination.home]), a [DestinationPage] of that tab titled with the
/// account's name, with a back button; the bottom bar and the sidebar keep
/// the tab.
class AccountDetailScreen extends ConsumerWidget {
  /// Creates S26 for account [accountId] below [tab].
  const new({super.key, required this.tab, required this.accountId});

  /// The destination S26 opened from.
  final AppDestination tab;

  /// The ID of the account shown.
  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final account = ref.watch(
      ledgerStateProvider.select(
        (state) => state.value?.snapshot.account(accountId),
      ),
    );
    return DestinationPage(
      destination: tab,
      title: account != null && account.deletedAt == null
          ? account.name
          : l10n.navMoneyAccounts,
      actions: [AccountDetailActions(accountId: accountId)],
      body: (context, padding) => RowFocusGroup(
        child: AccountDetailBody(accountId: accountId, padding: padding),
      ),
    );
  }
}

/// The buttons of S26 and S27 for the top bar (Story 4.18): "Sửa" (`edit`,
/// opens S25) and a menu ⋮ with "Điều chỉnh số dư" (not for a debit card),
/// for the members who may manage the account: on a shared account the
/// owner only, on a private fund its owner (an editor too, Story 6.2, D-1);
/// nothing for the others, or when the account is gone.
class AccountDetailActions extends ConsumerWidget {
  /// Creates the buttons for account [accountId].
  const new({super.key, required this.accountId});

  /// The ID of the account shown.
  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final account = ref.watch(
      ledgerStateProvider.select(
        (state) => state.value?.snapshot.account(accountId),
      ),
    );
    final current = shownHouseholdOf(ref.watch(currentHouseholdProvider));
    if (current == null || account == null || account.deletedAt != null) {
      return const SizedBox.shrink();
    }
    final canManage = current.can(
      account.visibility is PrivateVisibility
          ? HouseholdPermission.manageOwnPrivateFunds
          : HouseholdPermission.manageAccountsAndCategories,
    );
    final isGold = isGoldCode(account.currency);
    final canRecord = current.can(HouseholdPermission.recordTransactions);
    final isPrivate = account.visibility is PrivateVisibility;
    // Gold trades go to whoever may record, even without the right to
    // manage the account (a Writer on a shared gold account).
    final goldTrades = isGold && canRecord;
    if (!canManage && !goldTrades) return const SizedBox.shrink();
    // A private gold fund is never the source of a shared-ledger transfer
    // (its gold code would reach the shared document), so only buying is
    // offered there.
    final canSell = goldTrades && !isPrivate;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (canManage)
          IconButton(
            key: const ValueKey('account-detail-edit'),
            tooltip: l10n.accountDetailEdit,
            icon: const Icon(Symbols.edit_rounded),
            onPressed: () => unawaited(
              context.push<void>(AppRoutes.editMoneyAccount(accountId)),
            ),
          ),
        if (account.type != AccountType.debitCard)
          PopupMenuButton<VoidCallback>(
            key: const ValueKey('account-detail-menu'),
            tooltip: l10n.moneyAccountsMenu,
            icon: const Icon(Symbols.more_vert_rounded),
            onSelected: (action) => action(),
            itemBuilder: (context) => [
              if (canManage)
                PopupMenuItem(
                  key: const ValueKey('account-detail-adjust'),
                  value: () => unawaited(
                    context.push<void>(AppRoutes.balanceAdjustment(accountId)),
                  ),
                  child: Text(l10n.balanceAdjustmentTitle),
                ),
              if (goldTrades)
                PopupMenuItem(
                  key: const ValueKey('account-detail-buy-gold'),
                  value: () => unawaited(
                    openRecordForm(
                      context,
                      kind: TransactionKind.transfer,
                      transferPrefill: TransferPrefill(toAccountId: accountId),
                    ),
                  ),
                  child: Text(l10n.goldDetailBuy),
                ),
              if (canSell)
                PopupMenuItem(
                  key: const ValueKey('account-detail-sell-gold'),
                  value: () => unawaited(
                    openRecordForm(
                      context,
                      kind: TransactionKind.transfer,
                      transferPrefill: TransferPrefill(
                        fromAccountId: accountId,
                      ),
                    ),
                  ),
                  child: Text(l10n.goldDetailSell),
                ),
            ],
          ),
      ],
    );
  }
}

/// The content of S26 for account [accountId]:
///
/// - at the top the type line (as on its `account-card`), the "Không tính
///   vào tổng" and "Đã ẩn" tags, and the balance now ([accountBalance]; a
///   negative one with `−` in `expense-text`; none for a debit card);
/// - "Sửa" and "Điều chỉnh số dư" are on the top bar
///   ([AccountDetailActions]), not here;
/// - the Ngày / Tháng / Năm switcher (Ngày and the current period first;
///   kept by the screen only), with ‹ label › for the period (Ngày) or the
///   year (Tháng);
/// - the totals of the range shown: "Tiền vào", "Tiền ra" and "Số dư cuối
///   kỳ" (not for a debit card);
/// - Ngày: each day with a transaction touching the account, a heading
///   (the day, what came in and went out, the balance at its end) over its
///   [TransactionRow]s, which open S12; Tháng and Năm: one row per period
///   or year (the label, in, out, the balance at its end), a tap opening
///   Ngày on that period or Tháng on that year;
/// - "Không có Giao dịch trong khoảng này" when the range has nothing.
///
/// While the ledger has its first load, a skeleton; a missing or deleted
/// account: "Tài khoản tiền này không còn". Every figure is worked out from
/// the household's single ledger ([ledgerStateProvider]) by the functions
/// of `account_detail.dart`, never stored.
class AccountDetailBody extends ConsumerStatefulWidget {
  /// Creates the content for account [accountId], keeping [padding] clear
  /// of the bars.
  const new({
    super.key,
    required this.accountId,
    this.padding = EdgeInsets.zero,
  });

  /// The ID of the account shown.
  final String accountId;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  ConsumerState<AccountDetailBody> createState() => _AccountDetailBodyState();
}

class _AccountDetailBodyState extends ConsumerState<AccountDetailBody> {
  AccountDetailMode _mode = AccountDetailMode.day;

  /// A day of the period shown on Ngày; `null` for the current one.
  CalendarDay? _periodDay;

  /// The year shown on Tháng; `null` for the current one.
  int? _year;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final padding = widget.padding;
    final scrollPadding = padding.copyWith(
      // The content starts right under the bar: S26 puts the first day in
      // view at 360 x 800.
      top: padding.top,
      bottom: padding.bottom + AppSpacing.spaceXl,
    );
    final household = ref.watch(currentHouseholdProvider);
    final loading = ref.watch(ledgerStateProvider.select(isLedgerLoading));
    if (household.isLoading || loading) {
      return SingleChildScrollView(
        padding: scrollPadding,
        child: const BookSkeleton(),
      );
    }
    final current = shownHouseholdOf(household);
    // Only this account's own record, not the whole ledger: the figures
    // below come from providers keyed by the account and the range.
    final account = ref.watch(
      bookSnapshotProvider.select(
        (snapshot) => snapshot.account(widget.accountId),
      ),
    );
    Widget gone() => EmptyState(
      key: const ValueKey('account-detail-gone'),
      icon: AppDestination.accounts.icon,
      title: l10n.accountDetailGoneTitle,
      body: l10n.accountDetailGoneBody,
      padding: padding,
    );
    if (current == null || account == null || account.deletedAt != null) {
      return gone();
    }
    final language = ref.watch(appLanguageProvider);
    final startDay = current.periodStartDay;
    final today = todayOf(ref);
    final labels = _Labels(l10n, language, startDay, account.currency);
    final canRecord = current.can(HouseholdPermission.recordTransactions);

    final header = <Widget>[
      Consumer(
        builder: (context, ref, _) => _AccountHeader(
          account: account,
          snapshot: ref.watch(bookSnapshotProvider),
          language: language,
          today: today,
          canPay: current.can(HouseholdPermission.recordTransactions),
        ),
      ),
      const SizedBox(height: AppSpacing.spaceSm),
      _ModeSwitcher(
        mode: _mode,
        onChanged: (mode) => setState(() => _mode = mode),
      ),
      const SizedBox(height: AppSpacing.spaceXs),
    ];

    final List<Object> items;
    final AccountTotals totals;
    switch (_mode) {
      case AccountDetailMode.day:
        final period = periodRangeOf(_periodDay ?? today, startDay: startDay);
        final view = ref.watch(
          accountDaysViewProvider(widget.accountId, period),
        );
        if (view == null) return gone();
        totals = view.totals;
        header.add(
          _RangeNavigator(
            label: labels.period(period),
            previous: l10n.accountDetailPreviousPeriod,
            next: l10n.accountDetailNextPeriod,
            onStep: (step) => setState(
              () => _periodDay = shiftPeriod(
                period,
                step,
                startDay: startDay,
              ).first,
            ),
          ),
        );
        // One block per day, with its rows.
        items = [...view.days];
        RowFocusGroup.maybeOf(context)?.order = [
          for (final day in view.days)
            for (final entry in day.entries) entry.transaction.id,
        ];
      case AccountDetailMode.month:
        final year = _year ?? yearOf(today, startDay: startDay);
        final view = ref.watch(
          accountMonthsViewProvider(widget.accountId, year, startDay, today),
        );
        if (view == null) return gone();
        totals = view.totals;
        header.add(
          _RangeNavigator(
            label: l10n.accountDetailYearLabel('$year'),
            previous: l10n.accountDetailPreviousYear,
            next: l10n.accountDetailNextYear,
            onStep: (step) => setState(() => _year = year + step),
          ),
        );
        items = [
          for (final row in view.rows)
            _RangeItem(
              row: row,
              label: labels.period(row.range),
              onTap: () => setState(() {
                _mode = AccountDetailMode.day;
                _periodDay = row.range.first;
              }),
            ),
        ];
      case AccountDetailMode.year:
        final view = ref.watch(
          accountYearsViewProvider(widget.accountId, startDay, today),
        );
        if (view == null) return gone();
        totals = view.totals;
        items = [
          for (final row in view.rows)
            _RangeItem(
              row: row,
              label: l10n.accountDetailYearLabel(
                '${yearOf(row.range.first, startDay: startDay)}',
              ),
              onTap: () => setState(() {
                _mode = AccountDetailMode.month;
                _year = yearOf(row.range.first, startDay: startDay);
              }),
            ),
        ];
    }
    header
      ..add(const SizedBox(height: AppSpacing.spaceXs))
      ..add(
        _TotalsCard(
          totals: totals,
          currency: account.currency,
          language: language,
        ),
      );
    if (items.isEmpty) {
      header.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceLg),
          child: Text(
            l10n.accountDetailEmptyRange,
            key: const ValueKey('account-detail-empty'),
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(
              color: context.appColors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final indexByKey = <Key, int>{
      for (final (index, item) in items.indexed) _keyOf(item): index,
    };
    return CustomScrollView(
      key: const ValueKey('account-detail-list'),
      slivers: [
        SliverPadding(
          padding: scrollPadding.copyWith(bottom: 0),
          sliver: SliverConstrainedCrossAxis(
            maxExtent: mediumMaxContentWidth,
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: header,
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: scrollPadding.copyWith(top: 0),
          sliver: SliverConstrainedCrossAxis(
            maxExtent: mediumMaxContentWidth,
            sliver: SliverList.builder(
              itemCount: items.length,
              findChildIndexCallback: (key) => indexByKey[key],
              itemBuilder: (context, index) {
                final item = items[index];
                return switch (item) {
                  final AccountDay day => Padding(
                    key: _keyOf(item),
                    padding: EdgeInsets.only(
                      top: index == 0 ? 0 : DayGroup.dayGroupGap,
                    ),
                    child: DayGroup(
                      header: DayGroupHeader(
                        day: day.day,
                        today: today,
                        income: day.totals.inflow,
                        expense: day.totals.outflow,
                        closingBalance: day.totals.closingBalance,
                        currency: account.currency,
                        language: language,
                        account: true,
                        onRecord: canRecord
                            ? (focus) => unawaited(
                                openRecordForm(
                                  context,
                                  kind: TransactionKind.expense,
                                  date: day.day,
                                  accountId: account.id,
                                  returnFocus: focus,
                                ),
                              )
                            : null,
                      ),
                      rows: [
                        for (final entry in day.entries)
                          KeyedSubtree(
                            key: ValueKey(
                              'account-detail-tx-${entry.transaction.id}',
                            ),
                            child: TransactionRow(
                              entry: entry,
                              moment: TransactionRowMoment.time,
                            ),
                          ),
                      ],
                    ),
                  ),
                  final _RangeItem range => Padding(
                    key: _keyOf(item),
                    padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
                    child: _RangeRow(item: range, labels: labels),
                  ),
                  _ => const SizedBox.shrink(),
                };
              },
            ),
          ),
        ),
      ],
    );
  }

  static Key _keyOf(Object item) => switch (item) {
    final AccountDay day => ValueKey('account-detail-day-${day.day.iso}'),
    final _RangeItem range => ValueKey(
      'account-detail-row-${range.row.range.first.iso}',
    ),
    _ => ValueKey(item),
  };
}

/// A period or year row, with what a tap on it does.
final class _RangeItem {
  const new({required this.row, required this.label, required this.onTap});

  final AccountRangeRow row;
  final String label;
  final VoidCallback onTap;
}

/// The texts S26 builds from figures, in one language and currency.
final class _Labels {
  const new(this.l10n, this.language, this.startDay, this.currency);

  final AppLocalizations l10n;
  final AppLanguage language;
  final int startDay;
  final String currency;

  /// A period: "Tháng 11/2026" when periods start on the 1st, otherwise
  /// its first and last days.
  String period(DayRange range) {
    final first = range.first;
    if (startDay == 1) {
      return l10n.accountDetailMonthLabel('${first.month}', '${first.year}');
    }
    final last = range.last;
    return l10n.homePeriodRange(
      formatDay(first.year, first.month, first.day, language),
      formatDay(last.year, last.month, last.day, language),
    );
  }

  Money money(int minor) => Money(minor, currency);

  String spoken(int minor) => spokenMoney(l10n, language, money(minor));

  /// [label] then what came in and went out, and the closing balance.
  String sentence(String label, AccountTotals totals) {
    final closing = totals.closingBalance;
    return closing == null
        ? l10n.accountDetailRowSpokenNoBalance(
            label,
            spoken(totals.inflow),
            spoken(totals.outflow),
          )
        : l10n.accountDetailRowSpoken(
            label,
            spoken(totals.inflow),
            spoken(totals.outflow),
            spoken(closing),
          );
  }
}

/// The type line and tags of the account, and its balance now.
class _AccountHeader extends StatelessWidget {
  const new({
    required this.account,
    required this.snapshot,
    required this.language,
    required this.today,
    required this.canPay,
  });

  final Account account;
  final LedgerSnapshot snapshot;
  final AppLanguage language;
  final CalendarDay today;

  /// Whether the member may record transfers (the "Trả" button).
  final bool canPay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final isCard = account.type == AccountType.debitCard;
    final isCredit = account.type == AccountType.creditCard;
    final linkedId = account.linkedAccountId;
    final linkedName = linkedId == null
        ? null
        : snapshot.account(linkedId)?.name;
    final typeLine = isCard && linkedName != null
        ? l10n.accountDebitCardLine(linkedName)
        : accountTypeLabel(l10n, account.type);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ExcludeSemantics(
              child: Container(
                width: _headerIconSize,
                height: _headerIconSize,
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  accountTypeIcon(account.type),
                  size: _headerIconSize * 0.6,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSmMd),
            Expanded(
              child: Wrap(
                spacing: AppSpacing.spaceSm,
                runSpacing: AppSpacing.spaceXs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // A private fund: the badge in place of the type line
                  // (Story 6.1); the page title already reads the name.
                  if (showsPrivateFundBadge(account))
                    Semantics(
                      label: l10n.privateFundHeaderLabel,
                      excludeSemantics: true,
                      child: const PrivateFundBadge(),
                    )
                  else
                    Text(
                      typeLine,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  if (!account.includeInTotal && !isCard)
                    AccountTag(l10n.accountTagNotInTotal),
                  if (account.hidden) AccountTag(l10n.accountTagHidden),
                ],
              ),
            ),
          ],
        ),
        if (isCredit) ...[
          const SizedBox(height: AppSpacing.spaceSmMd),
          _CreditCardDebt(
            account: account,
            snapshot: snapshot,
            language: language,
          ),
          const SizedBox(height: AppSpacing.spaceSmMd),
          _CreditCardDue(
            account: account,
            snapshot: snapshot,
            language: language,
            today: today,
            canPay: canPay,
          ),
          const SizedBox(height: AppSpacing.spaceSmMd),
          _CreditCardBlock(account: account, snapshot: snapshot),
          _RunningInstallments(
            account: account,
            snapshot: snapshot,
            language: language,
            today: today,
            canRecord: canPay,
          ),
        ] else if (!isCard && isGoldCode(account.currency)) ...[
          const SizedBox(height: AppSpacing.spaceXs),
          GoldDetailHead(
            quantity: accountBalance(account, snapshot),
            language: language,
          ),
        ] else if (!isCard) ...[
          const SizedBox(height: AppSpacing.spaceXs),
          MergeSemantics(
            child: Column(
              key: const ValueKey('account-detail-balance'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.accountDetailCurrentBalance,
                  style: AppTypography.labelMd.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                MoneyText(
                  accountBalance(account, snapshot),
                  language: language,
                  style: AppTypography.currencyDisplay.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// "Dư nợ" of a credit card (Story 7.1): the unpaid card spending, the
/// balance sign-flipped and unsigned, in neutral text, with an explanation.
/// The accounts list still shows the signed balance.
class _CreditCardDebt extends StatelessWidget {
  const new({
    required this.account,
    required this.snapshot,
    required this.language,
  });

  final Account account;
  final LedgerSnapshot snapshot;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final debt = creditCardDebt(accountBalance(account, snapshot));
    return Column(
      key: const ValueKey('account-detail-debt'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.creditCardDebtLabel,
                style: AppTypography.labelMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              MoneyText(
                debt,
                language: language,
                style: AppTypography.currencyDisplay.copyWith(
                  color: colors.onSurface,
                ),
                semanticsLabel: spokenMoney(l10n, language, debt),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space2xs),
        Text(
          debt.minor == 0
              ? l10n.creditCardDebtNone
              : l10n.creditCardDebtExplain,
          key: const ValueKey('account-detail-debt-explain'),
          style: AppTypography.bodySm.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// "Số phải trả" of a credit card (Story 7.2): what is still to pay for the
/// last closed statement, with its cycle, spending and due date, and the
/// button "Trả (amount) từ (account)" that opens S11 as a transfer from the
/// paying account to the card. Nothing without a statement day and due day.
class _CreditCardDue extends StatelessWidget {
  const new({
    required this.account,
    required this.snapshot,
    required this.language,
    required this.today,
    required this.canPay,
  });

  final Account account;
  final LedgerSnapshot snapshot;
  final AppLanguage language;
  final CalendarDay today;
  final bool canPay;

  @override
  Widget build(BuildContext context) {
    final statement = creditCardStatement(account, snapshot, today);
    if (statement == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final due = statement.amountDue;
    String day(CalendarDay d) => formatDay(d.year, d.month, d.day, language);
    final payingId = account.payingAccountId;
    final paying = payingId == null ? null : snapshot.account(payingId);
    final showPay =
        canPay && due.minor > 0 && paying != null && paying.deletedAt == null;
    return Column(
      key: const ValueKey('account-detail-due'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.creditCardDueLabel,
                style: AppTypography.labelMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              MoneyText(
                due,
                language: language,
                style: AppTypography.currencyDisplay.copyWith(
                  color: colors.onSurface,
                ),
                semanticsLabel: spokenMoney(l10n, language, due),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space2xs),
        Text(
          due.minor == 0
              ? l10n.creditCardDueNone(day(statement.cycleEnd))
              : l10n.creditCardDueExplain(
                  day(statement.cycleStart),
                  day(statement.cycleEnd),
                  formatMoney(statement.spend, language),
                  day(statement.dueDate),
                ),
          key: const ValueKey('account-detail-due-explain'),
          style: AppTypography.bodySm.copyWith(color: colors.onSurfaceVariant),
        ),
        if (statement.paid.minor > 0 && due.minor > 0)
          Text(
            l10n.creditCardDuePart(
              formatMoney(statement.paid, language),
              day(statement.cycleEnd),
            ),
            key: const ValueKey('account-detail-due-paid'),
            style: AppTypography.bodySm.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        if (showPay) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          FilledButton.icon(
            key: const ValueKey('account-detail-pay'),
            onPressed: () => unawaited(
              openRecordForm(
                context,
                kind: TransactionKind.transfer,
                transferPrefill: TransferPrefill(
                  fromAccountId: paying.id,
                  toAccountId: account.id,
                  amountMinor: due.minor,
                ),
              ),
            ),
            icon: const Icon(Symbols.payments_rounded),
            label: Text(
              l10n.creditCardPayButton(formatMoney(due, language), paying.name),
            ),
          ),
        ],
      ],
    );
  }
}

/// The read-only "Thẻ" block of a credit card: paying account, statement
/// day and due day. They are edited in S25.
class _CreditCardBlock extends StatelessWidget {
  const new({required this.account, required this.snapshot});

  final Account account;
  final LedgerSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final payingId = account.payingAccountId;
    final payingName = payingId == null
        ? null
        : snapshot.account(payingId)?.name;
    final statementDay = account.statementDay;
    final dueDay = account.dueDay;
    final style = AppTypography.bodyMd.copyWith(color: colors.onSurface);
    return DecoratedBox(
      key: const ValueKey('account-detail-card-block'),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        boxShadow: context.appElevation.level1,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.creditCardBlockTitle,
                style: AppTypography.labelLg.copyWith(color: colors.onSurface),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              l10n.creditCardBlockPaying(
                payingName ?? l10n.creditCardBlockPayingGone,
              ),
              key: const ValueKey('account-detail-card-paying'),
              style: style,
            ),
            if (statementDay != null)
              Text(
                l10n.creditCardBlockStatement('$statementDay'),
                key: const ValueKey('account-detail-card-statement'),
                style: style,
              ),
            if (dueDay != null)
              Text(
                l10n.creditCardBlockDue('$dueDay'),
                key: const ValueKey('account-detail-card-due'),
                style: style,
              ),
          ],
        ),
      ),
    );
  }
}

/// "Trả góp đang chạy" of a credit card (Story 7.3): the installments with a
/// part still to close, each as "đã trả x/n · Còn lại X trên Y". Nothing
/// shows when the card has none.
class _RunningInstallments extends ConsumerWidget {
  const new({
    required this.account,
    required this.snapshot,
    required this.language,
    required this.today,
    required this.canRecord,
  });

  final Account account;
  final LedgerSnapshot snapshot;
  final AppLanguage language;
  final CalendarDay today;
  final bool canRecord;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final running = runningInstallments(account, snapshot, today);
    final canAttach =
        canRecord && attachableExpenses(account, snapshot).isNotEmpty;
    if (running.isEmpty && !canAttach) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('account-detail-installments'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.spaceSmMd),
        if (running.isNotEmpty)
          Semantics(
            header: true,
            child: Text(
              l10n.installmentRunningTitle,
              style: AppTypography.labelLg.copyWith(color: colors.onSurface),
            ),
          ),
        for (final entry in running) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          InstallmentBlock(
            entry: entry,
            language: language,
            showTitle: false,
            canChange: canRecord,
          ),
        ],
        if (canAttach) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TonalButton.icon(
              key: const ValueKey('account-detail-add-installment'),
              onPressed: () => unawaited(
                pickAttachInstallmentExpense(context, ref, card: account),
              ),
              icon: const Icon(Symbols.calendar_month_rounded),
              label: Text(l10n.installmentAttach),
            ),
          ),
        ],
      ],
    );
  }
}

/// The Ngày / Tháng / Năm switcher.
class _ModeSwitcher extends StatelessWidget {
  const new({required this.mode, required this.onChanged});

  final AccountDetailMode mode;
  final ValueChanged<AccountDetailMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SegmentedControl<AccountDetailMode>(
      key: const ValueKey('account-detail-mode'),
      label: l10n.accountDetailViewSwitcher,
      keyPrefix: 'account-detail-mode',
      values: AccountDetailMode.values,
      selected: mode,
      labelOf: (value) => switch (value) {
        AccountDetailMode.day => l10n.accountDetailViewDay,
        AccountDetailMode.month => l10n.accountDetailViewMonth,
        AccountDetailMode.year => l10n.accountDetailViewYear,
      },
      onSelected: onChanged,
    );
  }
}

/// ‹ [label] ›: the period or the year shown, with buttons to the one
/// before and the one after.
class _RangeNavigator extends StatelessWidget {
  const new({
    required this.label,
    required this.previous,
    required this.next,
    required this.onStep,
  });

  final String label;
  final String previous;
  final String next;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        IconButton(
          key: const ValueKey('account-detail-previous'),
          tooltip: previous,
          icon: const Icon(Symbols.chevron_left_rounded),
          onPressed: () => onStep(-1),
        ),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              label,
              key: const ValueKey('account-detail-range-label'),
              textAlign: TextAlign.center,
              style: AppTypography.labelLg.copyWith(color: colors.onSurface),
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('account-detail-next'),
          tooltip: next,
          icon: const Icon(Symbols.chevron_right_rounded),
          onPressed: () => onStep(1),
        ),
      ],
    );
  }
}

/// The totals of the range shown (DESIGN `summary-card`): "Tiền vào" and
/// "Tiền ra", then "Số dư cuối kỳ" (none for a debit card).
class _TotalsCard extends StatelessWidget {
  const new({
    required this.totals,
    required this.currency,
    required this.language,
  });

  final AccountTotals totals;
  final String currency;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final closing = totals.closingBalance;
    final stacked =
        MediaQuery.textScalerOf(context).scale(10) / 10 >=
        SummaryStripTokens.stackAtScale;
    Widget figure(String label, Money money, AmountTone tone, Key key) {
      final labelText = Text(
        label,
        style: AppTypography.labelMd.copyWith(color: colors.onSurfaceVariant),
      );
      final amount = FittedBox(
        fit: BoxFit.scaleDown,
        alignment: stacked
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: MoneyText(
          money,
          language: language,
          tone: tone,
          style: AppTypography.currencyBody.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
          ),
          semanticsLabel: spokenMoney(l10n, language, money),
        ),
      );
      return MergeSemantics(
        key: key,
        child: stacked
            ? Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.space2xs,
                ),
                child: Row(
                  children: [
                    Expanded(child: labelText),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Flexible(child: amount),
                  ],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [labelText, amount],
              ),
      );
    }

    final cells = [
      figure(
        l10n.accountDetailInflow,
        Money(totals.inflow, currency),
        AmountTone.income,
        const ValueKey('account-detail-inflow'),
      ),
      figure(
        l10n.accountDetailOutflow,
        Money(totals.outflow, currency),
        AmountTone.expense,
        const ValueKey('account-detail-outflow'),
      ),
      if (closing != null)
        figure(
          l10n.accountDetailClosingBalance,
          Money(closing, currency),
          AmountTone.neutral,
          const ValueKey('account-detail-closing'),
        ),
    ];
    return DecoratedBox(
      key: const ValueKey('account-detail-totals'),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: SummaryStripTokens.minHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.spaceSm,
            horizontal: AppSpacing.spaceMd,
          ),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: cells,
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (index, cell) in cells.indexed) ...[
                      if (index > 0) const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(child: cell),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// "+in −out" of [totals], signed and coloured, never cut.
class _InOut extends StatelessWidget {
  const new({required this.totals, required this.labels});

  final AccountTotals totals;
  final _Labels labels;

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.labelMd;
    return Wrap(
      spacing: AppSpacing.spaceSmMd,
      children: [
        MoneyText(
          labels.money(totals.inflow),
          language: labels.language,
          tone: AmountTone.income,
          style: style,
        ),
        MoneyText(
          labels.money(totals.outflow),
          language: labels.language,
          tone: AmountTone.expense,
          style: style,
        ),
      ],
    );
  }
}

/// A period (Tháng) or year (Năm) row: its label, what came in and went
/// out, and "Số dư cuối: X"; one button read as one sentence.
class _RangeRow extends StatelessWidget {
  const new({required this.item, required this.labels});

  final _RangeItem item;
  final _Labels labels;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final totals = item.row.totals;
    final closing = totals.closingBalance;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return Semantics(
      container: true,
      button: true,
      label: labels.sentence(item.label, totals),
      excludeSemantics: true,
      onTap: item.onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          borderRadius: radius,
          boxShadow: context.appElevation.level1,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: FocusRing(
            borderRadius: radius,
            child: InkWell(
              onTap: item.onTap,
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: accountDetailRowMinHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceMd,
                    vertical: AppSpacing.spaceSm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: AppSpacing.spaceSm,
                              runSpacing: AppSpacing.spaceXs,
                              children: [
                                Text(
                                  item.label,
                                  style: AppTypography.labelLg.copyWith(
                                    color: colors.onSurface,
                                  ),
                                ),
                                _InOut(totals: totals, labels: labels),
                              ],
                            ),
                            if (closing != null)
                              Text(
                                labels.l10n.accountDetailRowClosing(
                                  formatSignedMoney(
                                    labels.money(closing),
                                    AmountTone.neutral,
                                    labels.language,
                                  ),
                                ),
                                key: ValueKey(
                                  'account-detail-row-closing-'
                                  '${item.row.range.first.iso}',
                                ),
                                style: AppTypography.bodySm.copyWith(
                                  // A negative balance is always in
                                  // `expense-text`.
                                  color: closing < 0
                                      ? colors.expenseText
                                      : colors.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        Symbols.chevron_right_rounded,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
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
