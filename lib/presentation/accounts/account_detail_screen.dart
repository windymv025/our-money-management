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
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/reports/account_detail.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart';
import 'package:our_money/presentation/accounts/account_page_providers.dart';
import 'package:our_money/presentation/accounts/accounts_providers.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/book_filter_bar.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_selection.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/book_toolbar.dart';
import 'package:our_money/presentation/book/ledger_day_list.dart';
import 'package:our_money/presentation/book/ledger_scope.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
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

export 'package:our_money/presentation/accounts/account_page_providers.dart'
    show AccountDetailMode;

/// Minimum height of a period or year row of S26 (a touch target).
const double accountDetailRowMinHeight = 48;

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
      backOnExpanded: true,
      actions: [
        LedgerTitleActions(accountId: accountId),
        AccountDetailActions(accountId: accountId),
        if (account != null && account.deletedAt == null)
          BookHeaderActions(
            accountId: accountId,
            // Its gold code would reach the shared document, as for "Bán".
            canTransfer:
                !(isGoldCode(account.currency) &&
                    account.visibility is PrivateVisibility),
          ),
      ],
      body: (context, padding) => RowFocusGroup(
        child: AccountDetailBody(accountId: accountId, padding: padding),
      ),
    );
  }
}

/// The buttons of S26 and S27 for the top bar (Story 4.18): "Sửa" (`edit`,
/// opens S25) and a menu ⋮ with "Chọn" (Story 24.14, on the days, for who
/// may record) and "Điều chỉnh số dư" (not for a debit card),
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
    // Only the days have rows to choose.
    final canSelect =
        canRecord &&
        ref.watch(
          accountPageSelectionProvider(accountId)
              .select((choice) => choice.mode == AccountDetailMode.day),
        );
    if (!canManage && !goldTrades && !canSelect) return const SizedBox.shrink();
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
        if (canSelect ||
            ((canManage || goldTrades) &&
                account.type != AccountType.debitCard))
          PopupMenuButton<VoidCallback>(
            key: const ValueKey('account-detail-menu'),
            tooltip: l10n.moneyAccountsMenu,
            icon: const Icon(Symbols.more_vert_rounded),
            onSelected: (action) => action(),
            itemBuilder: (context) => [
              if (canSelect)
                PopupMenuItem(
                  key: const ValueKey('account-detail-select'),
                  value: () => ref
                      .read(rowSelectionProvider.notifier)
                      .enter(null, accountId),
                  child: Text(l10n.bookSelectAction),
                ),
              if (canManage && account.type != AccountType.debitCard)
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

/// The content of S26 for account [accountId], laid out like the book, with
/// the same parts:
///
/// - what only an account has ([_AccountHeader]: tags, the debt, due and
///   installments of a credit card, the quantity of gold), then the Ngày /
///   Tháng / Năm switcher ([accountPageSelectionProvider]); both scroll away;
/// - the range (‹ › or a swipe), with the search and filters on Ngày, and the
///   totals "Tiền vào", "Tiền ra" and "Số dư cuối kỳ" (not for a debit card);
///   on compact and medium windows they stay on top ([LedgerPinnedLayout]);
/// - Ngày: the [LedgerDayList] of the book, or its [BookTable] on expanded
///   windows, of [accountBookViewProvider]; Tháng and Năm: one row per period
///   or year (the label, in, out, the balance at its end), a tap opening Ngày
///   on that period or Tháng on that year;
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
  late ProviderContainer _container;

  String get _id => widget.accountId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container = ProviderScope.containerOf(context, listen: false);
  }

  @override
  void dispose() {
    // Rows chosen here are not chosen in the book. Later than the unmount:
    // providers do not change while the tree does.
    final container = _container;
    final id = _id;
    scheduleMicrotask(() {
      try {
        if (container.read(rowSelectionProvider).activeIn(id)) {
          container.read(rowSelectionProvider.notifier).exit();
        }
      } on Object catch (_) {
        // The app is closing: its providers are gone.
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final padding = widget.padding;
    final household = ref.watch(currentHouseholdProvider);
    final loading = ref.watch(ledgerStateProvider.select(isLedgerLoading));
    if (household.isLoading || loading) {
      return SingleChildScrollView(
        padding: padding.copyWith(bottom: padding.bottom + AppSpacing.spaceXl),
        child: const BookSkeleton(),
      );
    }
    final current = shownHouseholdOf(household);
    // Only this account's own record, not the whole ledger: the figures
    // below come from providers keyed by the account and the range.
    final account = ref.watch(
      bookSnapshotProvider.select((snapshot) => snapshot.account(_id)),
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
    // Other rows, or another way to list them: nothing stays chosen.
    void leaveSelection(Object? _, Object? _) {
      if (ref.read(rowSelectionProvider).activeIn(_id)) {
        ref.read(rowSelectionProvider.notifier).exit();
      }
    }

    ref
      ..listen(accountPageSelectionProvider(_id), leaveSelection)
      ..listen(accountFilterProvider(_id), leaveSelection);

    final choice = ref.watch(accountPageSelectionProvider(_id));
    final view = ref.watch(accountBookViewProvider(_id));
    if (view == null) return gone();
    final canRecord = current.can(HouseholdPermission.recordTransactions);
    final selecting =
        canRecord &&
        ref.watch(rowSelectionProvider.select((state) => state.activeIn(_id)));
    final lead = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Consumer(
          builder: (context, ref, _) => _AccountHeader(
            account: account,
            snapshot: ref.watch(bookSnapshotProvider),
            language: ref.watch(appLanguageProvider),
            today: todayOf(ref),
            canPay: canRecord,
          ),
        ),
        _ModeSwitcher(
          mode: choice.mode,
          onChanged: ref
              .read(accountPageSelectionProvider(_id).notifier)
              .selectMode,
        ),
      ],
    );
    return BookSelectionLayer(
      accountId: _id,
      bottom: padding.bottom,
      child: choice.mode == AccountDetailMode.day
          ? _days(
              view,
              lead,
              selecting
                  ? padding.copyWith(
                      bottom: padding.bottom + batchActionBarHeight,
                    )
                  : padding,
              canRecord: canRecord,
              selecting: selecting,
            )
          : _ranges(view, choice, lead, padding, account.currency),
    );
  }

  /// Ngày: the list or the table of the book.
  Widget _days(
    BookView view,
    Widget lead,
    EdgeInsets padding, {
    required bool canRecord,
    required bool selecting,
  }) {
    final results = view.results;
    final days = results ?? view.days;
    final rowFocus = RowFocusGroup.maybeOf(context)
      ?..order = [
        for (final day in days)
          for (final entry in day.entries) entry.transaction.id,
      ];
    const empty = _EmptyRange();
    final totals = LedgerTotals(view: view);
    if (windowClassOf(context) == WindowClass.expanded) {
      return BookTable(
        view: view,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _switcherWidth(lead),
            BookToolbar(view: view, filterable: true),
          ],
        ),
        summary: LedgerSummaryBar(view: view, totals: totals),
        empty: empty,
        padding: padding,
      );
    }
    final none = results == null ? empty : BookNoMatch(accountId: _id);
    return LedgerPinnedLayout(
      lead: lead,
      toolbar: BookToolbar(
        key: const ValueKey('book-toolbar-content'),
        view: view,
        filterable: true,
        summary: totals,
      ),
      padding: padding,
      onStep: selecting ? null : (step) => stepLedger(ref, view, step),
      builder: (slivers, listPadding) => KeyedSubtree(
        // A new period: a new list, at its start.
        key: ValueKey(view.range),
        child: LedgerDayList(
          view: view,
          days: ledgerDayItems(days, const []),
          headerSlivers: slivers,
          padding: listPadding,
          language: ref.watch(appLanguageProvider),
          canRecord: canRecord && !selecting,
          selectable: canRecord,
          empty: rowFocus == null
              ? none
              : Focus(focusNode: rowFocus.emptyFocus, child: none),
        ),
      ),
    );
  }

  /// Tháng and Năm: a row per period of the year, or per year.
  Widget _ranges(
    BookView days,
    AccountPageChoice choice,
    Widget lead,
    EdgeInsets padding,
    String currency,
  ) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final startDay = days.periodStartDay;
    final today = days.today;
    final labels = _Labels(l10n, language, currency);
    final page = ref.read(accountPageSelectionProvider(_id).notifier);
    final byMonth = choice.mode == AccountDetailMode.month;
    final year = choice.year ?? yearOf(today, startDay: startDay);
    final AccountTotals totals;
    final List<_RangeItem> items;
    if (byMonth) {
      final view = ref.watch(
        accountMonthsViewProvider(_id, year, startDay, today),
      );
      if (view == null) return const SizedBox.shrink();
      totals = view.totals;
      items = [
        for (final row in view.rows)
          _RangeItem(
            row: row,
            label: ledgerRangeName(l10n, language, row.range),
            onTap: () => page.openPeriod(row.range.first),
          ),
      ];
    } else {
      final view = ref.watch(accountYearsViewProvider(_id, startDay, today));
      if (view == null) return const SizedBox.shrink();
      totals = view.totals;
      items = [
        for (final row in view.rows)
          _RangeItem(
            row: row,
            label: l10n.accountDetailYearLabel(
              '${yearOf(row.range.first, startDay: startDay)}',
            ),
            onTap: () =>
                page.openYear(yearOf(row.range.first, startDay: startDay)),
          ),
      ];
    }
    // The same header as Ngày, on the year.
    final view = BookView(
      accountId: _id,
      range: yearRange(year, startDay: startDay),
      kind: ReportRangeKind.year,
      today: today,
      periodStartDay: startDay,
      weekStartDay: days.weekStartDay,
      currency: currency,
      loaded: true,
      days: const [],
    );
    final strip = SummaryStrip(
      income: totals.inflow,
      expense: totals.outflow,
      currency: currency,
      language: language,
      closingBalance: totals.closingBalance,
      account: true,
      showRemaining: false,
      showScope: false,
      flat: true,
    );
    List<Widget> rows(EdgeInsets padding) => [
      if (items.isEmpty)
        const SliverToBoxAdapter(child: _EmptyRange())
      else
        SliverPadding(
          padding: padding,
          sliver: SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, index) => Padding(
              key: ValueKey(
                'account-detail-row-${items[index].row.range.first.iso}',
              ),
              padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
              child: _RangeRow(item: items[index], labels: labels),
            ),
          ),
        ),
    ];
    if (windowClassOf(context) == WindowClass.expanded) {
      final colors = context.appColors;
      return CustomScrollView(
        key: const ValueKey('account-detail-ranges'),
        slivers: [
          SliverPadding(
            padding: padding.copyWith(
              top: padding.top + AppSpacing.spaceSmMd,
              bottom: 0,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _switcherWidth(lead),
                  const SizedBox(height: AppSpacing.spaceSm),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadius.lg),
                      ),
                      border: Border.all(color: colors.outlineVariant),
                      boxShadow: context.appElevation.level1,
                    ),
                    child: LedgerSummaryBar(
                      view: view,
                      totals: strip,
                      showSelector: byMonth,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ...rows(
            padding.copyWith(
              top: 0,
              bottom: padding.bottom + AppSpacing.spaceXl,
            ),
          ),
        ],
      );
    }
    return LedgerPinnedLayout(
      lead: lead,
      toolbar: BookToolbar(
        key: const ValueKey('book-toolbar-content'),
        view: view,
        filterable: false,
        showSelector: byMonth,
        summary: strip,
      ),
      padding: padding,
      onStep: byMonth ? page.step : null,
      builder: (slivers, listPadding) => CustomScrollView(
        key: ValueKey(('account-detail-ranges', choice.mode, year)),
        slivers: [...slivers, ...rows(listPadding)],
      ),
    );
  }

  /// [lead] of an expanded window: not as wide as the table.
  static Widget _switcherWidth(Widget lead) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: lead,
    ),
  );
}

/// "Không có Giao dịch trong khoảng này".
class _EmptyRange extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceLg),
    child: Text(
      AppLocalizations.of(context).accountDetailEmptyRange,
      key: const ValueKey('account-detail-empty'),
      textAlign: TextAlign.center,
      style: AppTypography.bodyMd.copyWith(
        color: context.appColors.onSurfaceVariant,
      ),
    ),
  );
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
  const new(this.l10n, this.language, this.currency);

  final AppLocalizations l10n;
  final AppLanguage language;
  final String currency;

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

/// What only the details of an account have: the card a debit card is linked
/// to, the private and "Không tính vào tổng", "Đã ẩn" tags, the debt, due and
/// installments of a credit card, the quantity of a gold account. Nothing for
/// a plain shared account: its balance is in the totals.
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
    final tags = <Widget>[
      if (showsPrivateFundBadge(account))
        Semantics(
          label: l10n.privateFundHeaderLabel,
          excludeSemantics: true,
          child: const PrivateFundBadge(),
        ),
      if (isCard && linkedName != null)
        Text(
          l10n.accountDebitCardLine(linkedName),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
      if (!account.includeInTotal && !isCard)
        AccountTag(l10n.accountTagNotInTotal),
      if (account.hidden) AccountTag(l10n.accountTagHidden),
    ];
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tags.isNotEmpty)
          Wrap(
            spacing: AppSpacing.spaceSm,
            runSpacing: AppSpacing.spaceXs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: tags,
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
        ],
      ],
    );
    final isGold = !isCard && isGoldCode(account.currency);
    if (tags.isEmpty && !isCredit && !isGold) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
      child: content,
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
