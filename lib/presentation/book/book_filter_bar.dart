import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/events/event_link.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart'
    show foldForSearch;
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart'
    show knownTags;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_type_labels.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/ledger_scope.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/keyboard_hub.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// How long the results must stay the same before screen readers hear "N
/// Giao dịch khớp".
const Duration bookMatchAnnounceDelay = Duration(milliseconds: 700);

/// The smallest height of the visible part of a filter chip (DESIGN
/// `filter-chip` `minHeight`); its touch area is
/// [AppSpacing.minTouchTarget] tall.
const double bookFilterChipMinHeight = 32;

/// Size of the icons of a filter chip.
const double bookFilterChipIconSize = 18;

/// The name of the chip of [field]: "Tài khoản tiền", "Danh mục"…
String bookFilterFieldLabel(AppLocalizations l10n, BookFilterField field) =>
    switch (field) {
      BookFilterField.accounts => l10n.bookFilterFieldAccounts,
      BookFilterField.categories => l10n.bookFilterFieldCategories,
      BookFilterField.creators => l10n.bookFilterFieldCreators,
      BookFilterField.tags => l10n.bookFilterFieldTags,
      BookFilterField.events => l10n.bookFilterFieldEvents,
      BookFilterField.kinds => l10n.bookFilterFieldKinds,
      BookFilterField.days => l10n.bookFilterFieldDays,
    };

/// The name of [kind] in the chip and the sheet "Loại".
String bookFilterKindLabel(AppLocalizations l10n, TransactionKind kind) =>
    switch (kind) {
      TransactionKind.income => l10n.bookKindIncome,
      TransactionKind.expense => l10n.bookKindExpense,
      TransactionKind.transfer => l10n.recordKindTransfer,
    };

/// "Mọi Quỹ", the choice of every account of [type].
String bookFilterTypeLabel(AppLocalizations l10n, AccountType type) =>
    l10n.bookFilterAllOfType(accountTypeChoiceLabel(l10n, type));

/// [days] as the chip "Khoảng thời gian" shows it: "10/11 – 15/11/2026"
/// (the year once when both days have the same one).
String bookFilterDaysText(
  AppLocalizations l10n,
  AppLanguage language,
  DayRange days,
) {
  final first = days.first;
  final last = days.last;
  return l10n.homePeriodRange(
    first.year == last.year
        ? formatDayMonth(first.month, first.day, language)
        : formatDay(first.year, first.month, first.day, language),
    formatDay(last.year, last.month, last.day, language),
  );
}

/// Orders two member names as the chip "Người tạo" lists them: without
/// regard to case or diacritics ("Đức" before "Vy"), then as written.
int compareMemberNames(String a, String b) {
  final byFolded = foldForSearch(a).text.compareTo(foldForSearch(b).text);
  return byFolded != 0 ? byFolded : a.compareTo(b);
}

/// One line of a filter sheet: a [BookFilterHeading] or a
/// [BookFilterOption].
sealed class BookFilterItem;

/// A heading between the options of a filter sheet ("Chi", "Thu", "Theo
/// loại").
final class BookFilterHeading extends BookFilterItem {
  /// Creates the heading [text].
  new(this.text);

  /// The text.
  final String text;
}

/// A choice of a filter sheet: [value], shown as [label], its row keyed
/// `book-filter-option-<keyName>`, set in when [indented] (a
/// subcategory).
final class BookFilterOption extends BookFilterItem {
  /// Creates the choice.
  new({
    required this.value,
    required this.label,
    required this.keyName,
    this.indented = false,
  });

  /// The value chosen: an account ID, an [AccountType], a category ID, a
  /// uid, a tag or a [TransactionKind].
  final Object value;

  /// The text of the row.
  final String label;

  /// The end of the key of the row.
  final String keyName;

  /// Whether the row is set in under the one above it.
  final bool indented;
}

/// The rows of the filter sheet and popover (DESIGN `book-toolbar`), in the
/// order of FR-25: Loại · Danh mục · Tài khoản tiền · Quỹ · Người tạo · Tag ·
/// Đám tiệc, then "Khoảng thời gian". "Quỹ" and "Tài khoản tiền" are two
/// views of the one account condition ([BookFilterField.accounts]).
enum BookFilterRow {
  /// "Loại".
  kinds(BookFilterField.kinds),

  /// "Danh mục".
  categories(BookFilterField.categories),

  /// "Tài khoản tiền": the account types but "Quỹ", and the accounts that
  /// are not funds.
  accounts(BookFilterField.accounts),

  /// "Quỹ": "Mọi Quỹ" and the funds.
  funds(BookFilterField.accounts),

  /// "Người tạo".
  creators(BookFilterField.creators),

  /// "Tag".
  tags(BookFilterField.tags),

  /// "Đám tiệc" (Story 15.3), after "Tag".
  events(BookFilterField.events),

  /// "Khoảng thời gian" (Story 4.5), kept as the last row.
  days(BookFilterField.days);

  new(this.field);

  /// The condition the row sets.
  final BookFilterField field;

  /// The scope of the account condition the row shows.
  BookAccountScope get scope => switch (this) {
    BookFilterRow.accounts => BookAccountScope.accounts,
    BookFilterRow.funds => BookAccountScope.funds,
    _ => BookAccountScope.all,
  };
}

/// Which part of the account condition a row or chip shows.
enum BookAccountScope {
  /// The whole condition (the chip).
  all,

  /// Everything but the funds ("Tài khoản tiền" row).
  accounts,

  /// The funds only ("Quỹ" row).
  funds,
}

/// The name of [row].
String bookFilterRowName(AppLocalizations l10n, BookFilterRow row) =>
    row == BookFilterRow.funds
    ? l10n.bookFilterFieldFunds
    : bookFilterFieldLabel(l10n, row.field);

/// The rows the filter of [view] offers: the details of an account leave out
/// "Tài khoản tiền" and "Quỹ", every row there is of that account.
List<BookFilterRow> bookFilterRowsOf(BookView view) => [
  for (final row in BookFilterRow.values)
    if (view.accountId == null || row.field != BookFilterField.accounts) row,
];

/// How many conditions are on (the search words are not counted).
int bookFilterCount(BookFilter filter) =>
    BookFilterField.values.where(filter.isSet).length;

/// The part of the account condition of [filter] that [scope] shows.
({Set<String> ids, Set<AccountType> types}) bookAccountSelection(
  BookFilter filter,
  LedgerSnapshot snapshot,
  BookAccountScope scope,
) {
  if (scope == BookAccountScope.all) {
    return (ids: filter.accountIds, types: filter.accountTypes);
  }
  final fundIds = {
    for (final account in liveAccountsInOrder(snapshot))
      if (account.type == AccountType.fund) account.id,
  };
  final funds = scope == BookAccountScope.funds;
  return (
    ids: {
      for (final id in filter.accountIds)
        if (fundIds.contains(id) == funds) id,
    },
    types: {
      for (final type in filter.accountTypes)
        if ((type == AccountType.fund) == funds) type,
    },
  );
}

/// The [BookLabels] of the book, from the providers.
BookLabels bookLabelsOf(WidgetRef ref, BuildContext context) => BookLabels(
  l10n: AppLocalizations.of(context),
  language: ref.watch(appLanguageProvider),
  snapshot: ref.watch(bookSnapshotProvider),
  memberNames: ref.watch(memberNamesProvider).value,
  fundOwnerNames: ref.watch(fundOwnerNamesProvider).value,
);

/// The DESIGN `text-field` "Tìm theo ghi chú" of the book: a label that
/// always shows (no placeholder), a `search` icon, and a button that clears
/// the words once there are some. Every change updates the results at
/// once. Its text follows the session's filter ([bookFilterProvider]), so
/// it comes back when the book is built again (another view, another
/// window size) and empties when the filters are cleared elsewhere.
///
/// With [onClose] a button "Đóng tìm" (`book-search-close`) follows the
/// field; [autofocus] gives the field the focus when it shows.
class BookSearchField extends ConsumerStatefulWidget {
  /// Creates the field.
  const new({super.key, this.accountId, this.autofocus = false, this.onClose});

  /// The account whose details are searched; `null` for the book.
  final String? accountId;

  /// Whether the field takes the focus when it is built.
  final bool autofocus;

  /// Called by the button "Đóng tìm", which only shows when it is given.
  final VoidCallback? onClose;

  @override
  ConsumerState<BookSearchField> createState() => _BookSearchFieldState();
}

class _BookSearchFieldState extends ConsumerState<BookSearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: ref.read(ledgerFilterProvider(widget.accountId)).query,
  );
  final FocusNode _focus = FocusNode(debugLabel: 'book-search');
  late final KeyboardHub _hub = ref.read(keyboardHubProvider);

  @override
  void initState() {
    super.initState();
    // `/` moves the focus here (Story 11.5).
    _hub.registerSearch(_focus);
  }

  @override
  void dispose() {
    _hub.unregisterSearch(_focus);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String text) =>
      ledgerFilterActions(ref, widget.accountId).setQuery(text);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final filter = ledgerFilterProvider(widget.accountId);
    ref.listen(filter.select((filter) => filter.query), (_, next) {
      if (_controller.text != next) _controller.text = next;
    });
    final field = TextField(
      key: const ValueKey('book-search'),
      controller: _controller,
      focusNode: _focus,
      autofocus: widget.autofocus,
      onChanged: _changed,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        labelText: l10n.bookSearchLabel,
        prefixIcon: const Icon(Symbols.search_rounded),
        suffixIcon: ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  key: const ValueKey('book-search-clear'),
                  tooltip: l10n.bookSearchClear,
                  icon: const Icon(Symbols.close_rounded),
                  onPressed: () {
                    _controller.clear();
                    _changed('');
                  },
                ),
        ),
      ),
    );
    final onClose = widget.onClose;
    if (onClose == null) return field;
    return Row(
      children: [
        Expanded(child: field),
        IconButton(
          key: const ValueKey('book-search-close'),
          tooltip: l10n.bookSearchClose,
          icon: const Icon(Symbols.keyboard_arrow_up_rounded),
          onPressed: onClose,
        ),
      ],
    );
  }
}

/// What the chip or row of [field] keeps, as it shows it. [scope] limits
/// the account condition to the part a row shows.
String bookFilterValue(
  BookFilterField field,
  BookFilter filter,
  BookLabels labels,
  BookView view, {
  BookAccountScope scope = BookAccountScope.all,
}) {
  final l10n = labels.l10n;
  String many(List<String> names) => names.length == 1
      ? names.single
      : l10n.bookFilterMore(names.first, names.length - 1);
  final snapshot = labels.snapshot;
  switch (field) {
    case BookFilterField.accounts:
      final selection = bookAccountSelection(filter, snapshot, scope);
      if (selection.ids.isEmpty && selection.types.isEmpty) {
        return l10n.bookFilterAll;
      }
      final order = {
        for (final (index, account) in liveAccountsInOrder(snapshot).indexed)
          account.id: index,
      };
      final ids = selection.ids.toList()
        ..sort(
          (a, b) =>
              (order[a] ?? order.length).compareTo(order[b] ?? order.length),
        );
      return many([
        for (final type in AccountType.values)
          if (selection.types.contains(type)) bookFilterTypeLabel(l10n, type),
        for (final id in ids)
          snapshot.account(id)?.name ?? l10n.bookMissingAccount,
      ]);
    case BookFilterField.categories:
      if (!filter.isSet(field)) return l10n.bookFilterAll;
      final order = {
        for (final (index, option) in _categoryOptions(
          l10n,
          snapshot,
        ).whereType<BookFilterOption>().indexed)
          option.value: index,
      };
      final ids = filter.categoryIds.toList()
        ..sort(
          (a, b) =>
              (order[a] ?? order.length).compareTo(order[b] ?? order.length),
        );
      return many([
        for (final id in ids)
          categoryOwnName(
                snapshot,
                id,
                deletedSuffix: l10n.categoryDeletedSuffix,
              ) ??
              l10n.bookMissingCategory,
      ]);
    case BookFilterField.creators:
      if (!filter.isSet(field)) return l10n.bookFilterEveryone;
      final names = [
        for (final uid in filter.creators) _memberName(labels, uid),
      ]..sort(compareMemberNames);
      return many(names);
    case BookFilterField.tags:
      if (!filter.isSet(field)) return l10n.bookFilterAll;
      return many(
        filter.tags.toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
      );
    case BookFilterField.events:
      if (!filter.isSet(field)) return l10n.bookFilterAll;
      final names = [for (final id in filter.eventIds) _eventName(labels, id)]
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return many(names);
    case BookFilterField.kinds:
      if (!filter.isSet(field)) return l10n.bookFilterAll;
      return [
        for (final kind in const [
          TransactionKind.expense,
          TransactionKind.income,
          TransactionKind.transfer,
        ])
          if (filter.kinds.contains(kind)) bookFilterKindLabel(l10n, kind),
      ].join(', ');
    case BookFilterField.days:
      final days = filter.days;
      if (days == null) return _wholeRange(l10n, view);
      return bookFilterDaysText(l10n, labels.language, days);
  }
}

/// The name of event [id] as the filter shows it, "… (đã xoá)" when it is
/// deleted; an event the snapshot does not have reads as its ID is unknown.
String _eventName(BookLabels labels, String id) {
  final event = labels.snapshot.event(id);
  if (event == null) return labels.l10n.bookFilterFieldEvents;
  return event.deletedAt == null
      ? event.name
      : labels.l10n.recordEventDeletedName(event.name);
}

String _memberName(BookLabels labels, String uid) =>
    labels.memberName(uid) ?? labels.l10n.bookFormerMember;

String _wholeRange(AppLocalizations l10n, BookView view) =>
    view.kind == ReportRangeKind.period
    ? l10n.bookFilterWholePeriod
    : l10n.bookFilterWholeRange;

/// The choices of the sheet "Danh mục": the expense categories, then the
/// income ones, each parent followed by its subcategories set in.
List<BookFilterItem> _categoryOptions(
  AppLocalizations l10n,
  LedgerSnapshot snapshot,
) => [
  for (final (kind, heading) in [
    (CategoryKind.expense, l10n.bookKindExpense),
    (CategoryKind.income, l10n.bookKindIncome),
  ])
    ...() {
      final tree = categoryTree(snapshot, kind);
      if (tree.isEmpty) return const <BookFilterItem>[];
      final hiddenChildren = <String, List<Category>>{};
      for (final hidden in tree.hidden) {
        if (hidden.parent case final parent?) {
          (hiddenChildren[parent.id] ??= []).add(hidden.category);
        }
      }
      BookFilterOption option(Category category, {bool indented = false}) =>
          BookFilterOption(
            value: category.id,
            label: category.name,
            keyName: category.id,
            indented: indented,
          );
      return <BookFilterItem>[
        BookFilterHeading(heading),
        for (final node in tree.active) ...[
          option(node.parent),
          for (final child in [
            ...node.children,
            ...?hiddenChildren[node.parent.id],
          ]..sort(compareCategories))
            option(child, indented: true),
        ],
        for (final hidden in tree.hidden)
          if (hidden.parent == null) ...[
            option(hidden.category),
            for (final child in hidden.children) option(child, indented: true),
          ],
      ];
    }(),
];

/// Opens the pickers of the filter fields: the sheet of a field with its
/// choices (Story 4.5), the same for a chip, a row of the filter sheet and
/// a row of the popover. A tap on a choice checks or unchecks it; "Xong"
/// applies them, closing the sheet otherwise changes nothing. Once a picker
/// is closed, [returnFocus] says which node gets the focus back.
class BookFilterPicker {
  /// Creates the picker of [view], showing its sheets over [context].
  ///
  /// [notifier] is read before any sheet opens: the widgets that opened it
  /// may be gone when it closes (the header moves when the window class
  /// changes), and the choice still applies to the session's filters.
  const new({
    required this.context,
    required this.notifier,
    required this.labels,
    required this.view,
    this.returnFocus,
  });

  /// Where the sheets open from.
  final BuildContext context;

  /// The session's filters.
  final LedgerFilterActions notifier;

  /// The names of the ledger.
  final BookLabels labels;

  /// The book shown.
  final BookView view;

  /// The node that gets the focus back after the picker of a field closed,
  /// or `null` for none.
  final FocusNode? Function(BookFilterField field)? returnFocus;

  /// Opens the picker of [row].
  Future<void> openRow(BookFilterRow row) => open(row.field, scope: row.scope);

  /// Opens the picker of [field]; the account condition is shown as a whole
  /// unless [scope] limits it.
  Future<void> open(
    BookFilterField field, {
    BookAccountScope scope = BookAccountScope.all,
  }) async {
    final l10n = labels.l10n;
    final snapshot = labels.snapshot;
    final filter = view.filter;
    switch (field) {
      case BookFilterField.accounts:
        bool shown(Account account) => switch (scope) {
          BookAccountScope.all => true,
          BookAccountScope.accounts => account.type != AccountType.fund,
          BookAccountScope.funds => account.type == AccountType.fund,
        };
        final accounts = liveAccountsInOrder(snapshot).where(shown).toList();
        final types = {for (final account in accounts) account.type};
        final here = bookAccountSelection(filter, snapshot, scope);
        final chosen = await _pick(
          field,
          [
            if (types.isNotEmpty) BookFilterHeading(l10n.bookFilterByType),
            for (final type in AccountType.values)
              if (types.contains(type))
                BookFilterOption(
                  value: type,
                  label: bookFilterTypeLabel(l10n, type),
                  keyName: 'type-${type.wireName}',
                ),
            if (accounts.isNotEmpty)
              BookFilterHeading(l10n.bookFilterByAccount),
            for (final account in accounts)
              BookFilterOption(
                value: account.id,
                label: account.name,
                keyName: account.id,
              ),
          ],
          {...here.types, ...here.ids},
          title: scope == BookAccountScope.funds
              ? l10n.bookFilterFieldFunds
              : null,
        );
        if (chosen == null) return;
        // The other view of the condition keeps what it holds.
        final other = scope == BookAccountScope.all
            ? (ids: const <String>{}, types: const <AccountType>{})
            : bookAccountSelection(
                filter,
                snapshot,
                scope == BookAccountScope.funds
                    ? BookAccountScope.accounts
                    : BookAccountScope.funds,
              );
        notifier.setAccounts(
          {...chosen.whereType<String>(), ...other.ids},
          {...chosen.whereType<AccountType>(), ...other.types},
        );
      case BookFilterField.categories:
        final chosen = await _pick(
          field,
          _categoryOptions(l10n, snapshot),
          filter.categoryIds,
        );
        if (chosen == null) return;
        notifier.setCategories(chosen.whereType<String>().toSet());
      case BookFilterField.creators:
        final creators = [
          for (final uid in bookCreatorsOf(snapshot))
            (uid: uid, name: _memberName(labels, uid)),
        ]..sort((a, b) => compareMemberNames(a.name, b.name));
        final chosen = await _pick(field, [
          for (final (:uid, :name) in creators)
            BookFilterOption(value: uid, label: name, keyName: uid),
        ], filter.creators);
        if (chosen == null) return;
        notifier.setCreators(chosen.whereType<String>().toSet());
      case BookFilterField.tags:
        final chosen = await _pick(
          field,
          [
            for (final tag in knownTags(snapshot))
              BookFilterOption(value: tag, label: tag, keyName: 'tag-$tag'),
          ],
          filter.tags,
          empty: l10n.bookFilterNoTags,
        );
        if (chosen == null) return;
        notifier.setTags(chosen.whereType<String>().toSet());
      case BookFilterField.events:
        final today = view.today;
        final shown = pickableEventsForFilter(snapshot, today, filter.eventIds);
        final chosen = await _pick(
          field,
          [
            for (final event in shown)
              BookFilterOption(
                value: event.id,
                label: event.deletedAt == null
                    ? event.name
                    : l10n.recordEventDeletedName(event.name),
                keyName: 'event-${event.id}',
              ),
          ],
          filter.eventIds,
          empty: l10n.bookFilterNoEvents,
        );
        if (chosen == null) return;
        notifier.setEventIds(chosen.whereType<String>().toSet());
      case BookFilterField.kinds:
        final chosen = await _pick(field, [
          for (final kind in TransactionKind.values)
            BookFilterOption(
              value: kind,
              label: bookFilterKindLabel(l10n, kind),
              keyName: 'kind-${kind.wireName}',
            ),
        ], filter.kinds);
        if (chosen == null) return;
        notifier.setKinds(chosen.whereType<TransactionKind>().toSet());
      case BookFilterField.days:
        await _pickDays();
    }
  }

  /// Opens the sheet of [field] with [items], [selected] checked; the
  /// choices once "Xong" is tapped, or `null` when it is closed.
  Future<Set<Object>?> _pick(
    BookFilterField field,
    List<BookFilterItem> items,
    Set<Object> selected, {
    String? empty,
    String? title,
  }) async {
    final chosen = await showAppModalBottomSheet<Set<Object>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: pickerSheetConstraintsOf(context),
      builder: (context) => BookFilterSheet(
        title:
            title ?? bookFilterFieldLabel(AppLocalizations.of(context), field),
        items: items,
        selected: selected,
        empty: empty,
      ),
    );
    _refocus(field);
    return chosen;
  }

  /// The sheet "Khoảng thời gian": "Cả Kỳ" (or "Cả khoảng") or "Chọn
  /// ngày…", which opens the date range picker within the range shown.
  /// Closing either changes nothing.
  Future<void> _pickDays() async {
    final l10n = labels.l10n;
    final days = view.filter.days;
    final pick = await showAppModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: pickerSheetConstraintsOf(context),
      builder: (context) => PickerSheetFrame(
        title: l10n.bookFilterFieldDays,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PickerRow(
              key: const ValueKey('book-filter-whole'),
              title: _wholeRange(l10n, view),
              selected: days == null,
              onTap: () => Navigator.of(context).pop(false),
            ),
            PickerRow(
              key: const ValueKey('book-filter-pick-days'),
              title: l10n.bookFilterPickDays,
              subtitle: days == null
                  ? null
                  : bookFilterDaysText(l10n, labels.language, days),
              selected: days != null,
              onTap: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
    if (pick == null || !context.mounted) {
      _refocus(BookFilterField.days);
      return;
    }
    if (!pick) {
      notifier.setDays(null);
      _refocus(BookFilterField.days);
      return;
    }
    final range = view.range;
    final initial = days ?? range;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: _dateOf(range.first),
      lastDate: _dateOf(range.last),
      currentDate: _dateOf(view.today),
      initialDateRange: DateTimeRange(
        start: _dateOf(initial.first),
        end: _dateOf(initial.last),
      ),
    );
    _refocus(BookFilterField.days);
    if (picked == null || !context.mounted) return;
    notifier.setDays(
      DayRange(
        CalendarDay(picked.start.year, picked.start.month, picked.start.day),
        CalendarDay(picked.end.year, picked.end.month, picked.end.day),
      ),
    );
  }

  void _refocus(BookFilterField field) {
    if (context.mounted) returnFocus?.call(field)?.requestFocus();
  }

  static DateTime _dateOf(CalendarDay day) =>
      DateTime(day.year, day.month, day.day);
}

/// The `filter-chip`s of the book for [view], one for each condition that
/// is on (no chip for a field that keeps everything), in the order of
/// [BookFilterField]: Tài khoản tiền · Danh mục · Người tạo · Tag · Đám tiệc ·
/// Loại · Khoảng thời gian. A chip shows a `check`, what it keeps ("Tài khoản
/// tiền: Techcombank +2") and its own ✕ ("Xoá bộ lọc Danh mục"). A tap opens
/// the chip's sheet; Escape or closing it changes nothing and gives the focus
/// back to the chip. The chips scroll sideways on compact and medium
/// windows and wrap on expanded ones. With no condition on, nothing shows.
class BookFilterChips extends ConsumerStatefulWidget {
  /// Creates the chips of [view].
  const new({super.key, required this.view});

  /// The book shown.
  final BookView view;

  @override
  ConsumerState<BookFilterChips> createState() => _BookFilterChipsState();
}

class _BookFilterChipsState extends ConsumerState<BookFilterChips> {
  final Map<BookFilterField, FocusNode> _focus = {
    for (final field in BookFilterField.values)
      field: FocusNode(debugLabel: 'BookFilter ${field.name}'),
  };

  @override
  void dispose() {
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = bookLabelsOf(ref, context);
    final view = widget.view;
    final filter = view.filter;
    final notifier = ledgerFilterActions(ref, view.accountId);
    final picker = BookFilterPicker(
      context: context,
      notifier: notifier,
      labels: labels,
      view: view,
      returnFocus: (field) => _focus[field],
    );
    final chips = [
      for (final field in BookFilterField.values)
        if (filter.isSet(field))
          _FilterChip(
            key: ValueKey('book-filter-${field.name}'),
            clearKey: ValueKey('book-filter-${field.name}-clear'),
            focusNode: _focus[field]!,
            field: bookFilterFieldLabel(l10n, field),
            value: bookFilterValue(field, filter, labels, view),
            onOpen: () => unawaited(picker.open(field)),
            onClear: () => notifier.clear(field),
          ),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: windowClassOf(context) == WindowClass.expanded
          ? Wrap(spacing: AppSpacing.spaceSm, children: chips)
          : SingleChildScrollView(
              key: const ValueKey('book-filter-chips'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (index, chip) in chips.indexed) ...[
                    if (index > 0) const SizedBox(width: AppSpacing.spaceXs),
                    chip,
                  ],
                ],
              ),
            ),
    );
  }
}

/// One `filter-chip` of a condition that is on: "[field]: [value]" on
/// `primary-container` with a leading `check` and its own ✕.
/// The visible chip is at least [bookFilterChipMinHeight] tall in a touch
/// area [AppSpacing.minTouchTarget] tall; the ✕ has a touch area of its
/// own, beside the chip's.
class _FilterChip extends StatelessWidget {
  const new({
    super.key,
    required this.clearKey,
    required this.focusNode,
    required this.field,
    required this.value,
    required this.onOpen,
    required this.onClear,
  });

  final Key clearKey;
  final FocusNode focusNode;
  final String field;
  final String value;
  final VoidCallback onOpen;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final background = colors.primaryContainer;
    final foreground = colors.onPrimaryContainer;
    final text = l10n.bookFilterChip(field, value);
    const touchPadding = EdgeInsets.symmetric(
      vertical: (AppSpacing.minTouchTarget - bookFilterChipMinHeight) / 2,
    );
    const startRadius = BorderRadius.horizontal(
      left: Radius.circular(AppRadius.full),
    );
    final main = Semantics(
      button: true,
      selected: true,
      label: text,
      excludeSemantics: true,
      onTap: onOpen,
      child: FocusRing(
        borderRadius: startRadius,
        child: InkWell(
          focusNode: focusNode,
          onTap: onOpen,
          customBorder: const RoundedRectangleBorder(borderRadius: startRadius),
          child: Padding(
            padding: touchPadding,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: background,
                borderRadius: startRadius,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: bookFilterChipMinHeight,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: AppSpacing.spaceSmMd,
                    end: AppSpacing.spaceXs,
                    top: AppSpacing.spaceXs,
                    bottom: AppSpacing.spaceXs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Symbols.check_rounded,
                        size: bookFilterChipIconSize,
                        color: foreground,
                      ),
                      const SizedBox(width: AppSpacing.spaceXs),
                      Text(
                        text,
                        style: AppTypography.labelMd.copyWith(
                          color: foreground,
                        ),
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
    final chip = Material(
      type: MaterialType.transparency,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          main,
          _ClearButton(
            key: clearKey,
            label: l10n.bookFilterClearField(field),
            background: background,
            foreground: foreground,
            onTap: onClear,
          ),
        ],
      ),
    );
    // Kept: the chip and its ✕ are as tall as the taller of the two.
    return IntrinsicHeight(child: chip);
  }
}

/// The ✕ of an active chip: the round end of the chip, with a touch area
/// [AppSpacing.minTouchTarget] square of its own, read [label].
class _ClearButton extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const endRadius = BorderRadius.horizontal(
      right: Radius.circular(AppRadius.full),
    );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: FocusRing(
          borderRadius: endRadius,
          child: InkWell(
            onTap: onTap,
            customBorder: const RoundedRectangleBorder(borderRadius: endRadius),
            child: SizedBox(
              width: AppSpacing.minTouchTarget,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical:
                      (AppSpacing.minTouchTarget - bookFilterChipMinHeight) / 2,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: endRadius,
                  ),
                  child: Center(
                    child: Icon(
                      Symbols.close_rounded,
                      size: bookFilterChipIconSize,
                      color: foreground,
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

/// A filter sheet of the book (DESIGN `picker-sheet`): [title] with
/// "Xong", then [items], each choice a row read with whether it is chosen;
/// a tap checks or unchecks it. "Xong" closes it with the choices; closing
/// it otherwise returns `null`. With no choice at all it says [empty].
class BookFilterSheet extends StatefulWidget {
  /// Creates the sheet.
  const new({
    super.key,
    required this.title,
    required this.items,
    required this.selected,
    this.empty,
  });

  /// The name of the chip.
  final String title;

  /// The headings and choices, in order.
  final List<BookFilterItem> items;

  /// The values chosen when it opens.
  final Set<Object> selected;

  /// What it says when [items] is empty.
  final String? empty;

  @override
  State<BookFilterSheet> createState() => _BookFilterSheetState();
}

class _BookFilterSheetState extends State<BookFilterSheet> {
  late final Set<Object> _selected = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final empty = widget.empty;
    return PickerSheetFrame(
      title: widget.title,
      action: TextButton(
        key: const ValueKey('book-filter-done'),
        onPressed: () => Navigator.of(context).pop(Set<Object>.of(_selected)),
        child: Text(l10n.bookFilterDone),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.items.isEmpty && empty != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceMd),
              child: Text(
                empty,
                key: const ValueKey('book-filter-empty'),
                style: AppTypography.bodyMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          for (final item in widget.items)
            switch (item) {
              BookFilterHeading(:final text) => Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.spaceSmMd,
                  bottom: AppSpacing.spaceXs,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    text,
                    style: AppTypography.labelMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              final BookFilterOption option => PickerRow(
                key: ValueKey('book-filter-option-${option.keyName}'),
                title: option.label,
                leading: option.indented
                    ? const SizedBox(width: AppSpacing.spaceSm)
                    : null,
                selected: _selected.contains(option.value),
                onTap: () => setState(() {
                  if (!_selected.remove(option.value)) {
                    _selected.add(option.value);
                  }
                }),
              ),
            },
        ],
      ),
    );
  }
}

/// The empty state of the book when its search and filters keep nothing:
/// "Không có Giao dịch khớp." with "Xoá bộ lọc", which drops the search
/// and every filter.
class BookNoMatch extends ConsumerWidget {
  /// Creates the empty state.
  const new({super.key, this.accountId});

  /// The account whose details are searched; `null` for the book.
  final String? accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      key: const ValueKey('book-no-match'),
      icon: Symbols.search_off_rounded,
      title: l10n.bookNoMatchTitle,
      body: l10n.bookNoMatchBody,
      action: TonalButton(
        key: const ValueKey('book-filter-clear-all'),
        onPressed: () => ledgerFilterActions(ref, accountId).clearAll(),
        child: Text(l10n.bookFilterClearAll),
      ),
    );
  }
}

/// Tells screen readers "N Giao dịch khớp" ([count]) politely, without
/// moving the focus, once [filter] and [count] stay the same for
/// [bookMatchAnnounceDelay]; nothing while [count] is `null` (no search or
/// filter).
class BookMatchAnnouncer extends StatefulWidget {
  /// Creates the announcer around [child].
  const new({
    super.key,
    required this.filter,
    required this.count,
    required this.child,
  });

  /// The search and filters of the book.
  final BookFilter filter;

  /// How many rows match, or `null` when nothing is searched or filtered.
  final int? count;

  /// The widget below.
  final Widget child;

  @override
  State<BookMatchAnnouncer> createState() => _BookMatchAnnouncerState();
}

class _BookMatchAnnouncerState extends State<BookMatchAnnouncer> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(BookMatchAnnouncer old) {
    super.didUpdateWidget(old);
    if (old.filter != widget.filter || old.count != widget.count) _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    final count = widget.count;
    if (count == null) return;
    _timer = Timer(bookMatchAnnounceDelay, () {
      if (!mounted) return;
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          AppLocalizations.of(context).bookFilterMatchCount(count),
          Directionality.of(context),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
