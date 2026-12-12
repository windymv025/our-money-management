// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The choice of the book in this session ([BookChoice]): by default the
/// day list of the period of today. Back to the default when another
/// household opens. Kept while the app runs, never stored.

@ProviderFor(BookSelection)
final bookSelectionProvider = BookSelectionProvider._();

/// The choice of the book in this session ([BookChoice]): by default the
/// day list of the period of today. Back to the default when another
/// household opens. Kept while the app runs, never stored.
final class BookSelectionProvider
    extends $NotifierProvider<BookSelection, BookChoice> {
  /// The choice of the book in this session ([BookChoice]): by default the
  /// day list of the period of today. Back to the default when another
  /// household opens. Kept while the app runs, never stored.
  BookSelectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookSelectionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookSelectionHash();

  @$internal
  @override
  BookSelection create() => BookSelection();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookChoice value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookChoice>(value),
    );
  }
}

String _$bookSelectionHash() => r'5568ed3ff01ba8ba9b331f3b417f9836df1bc211';

/// The choice of the book in this session ([BookChoice]): by default the
/// day list of the period of today. Back to the default when another
/// household opens. Kept while the app runs, never stored.

abstract class _$BookSelection extends $Notifier<BookChoice> {
  BookChoice build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookChoice, BookChoice>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookChoice, BookChoice>,
              BookChoice,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The book of the current household (S13, S14): the range of the
/// session's choice ([bookSelectionProvider], by default the period of
/// today), computed from the household's period start day and first day of
/// the week and the app clock ([bookRangeOf]), and the days of that range
/// ([bookDays]), with the results of the session's search and filters
/// ([bookFilterProvider], Story 4.5) while they keep less than everything;
/// `null` while there is no household shown. Not loaded while
/// the ledger is on its first load ([isLedgerLoading]). Read only from the
/// household's single ledger ([ledgerStateProvider]), never its own query.

@ProviderFor(bookView)
final bookViewProvider = BookViewProvider._();

/// The book of the current household (S13, S14): the range of the
/// session's choice ([bookSelectionProvider], by default the period of
/// today), computed from the household's period start day and first day of
/// the week and the app clock ([bookRangeOf]), and the days of that range
/// ([bookDays]), with the results of the session's search and filters
/// ([bookFilterProvider], Story 4.5) while they keep less than everything;
/// `null` while there is no household shown. Not loaded while
/// the ledger is on its first load ([isLedgerLoading]). Read only from the
/// household's single ledger ([ledgerStateProvider]), never its own query.

final class BookViewProvider
    extends $FunctionalProvider<BookView?, BookView?, BookView?>
    with $Provider<BookView?> {
  /// The book of the current household (S13, S14): the range of the
  /// session's choice ([bookSelectionProvider], by default the period of
  /// today), computed from the household's period start day and first day of
  /// the week and the app clock ([bookRangeOf]), and the days of that range
  /// ([bookDays]), with the results of the session's search and filters
  /// ([bookFilterProvider], Story 4.5) while they keep less than everything;
  /// `null` while there is no household shown. Not loaded while
  /// the ledger is on its first load ([isLedgerLoading]). Read only from the
  /// household's single ledger ([ledgerStateProvider]), never its own query.
  BookViewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookViewProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookViewHash();

  @$internal
  @override
  $ProviderElement<BookView?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BookView? create(Ref ref) {
    return bookView(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookView? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookView?>(value),
    );
  }
}

String _$bookViewHash() => r'4cb9d312080b9d3e790e7b2f644129f62b1eea28';

/// The search and filters of the book in this session ([BookFilter]): by
/// default none. Back to none when another household opens and when the
/// user goes to a destination other than the book (the shell clears it);
/// kept when the view, the range, the orientation or the window size
/// change. Never stored on the device or the server.

@ProviderFor(BookFilterNotifier)
final bookFilterProvider = BookFilterNotifierProvider._();

/// The search and filters of the book in this session ([BookFilter]): by
/// default none. Back to none when another household opens and when the
/// user goes to a destination other than the book (the shell clears it);
/// kept when the view, the range, the orientation or the window size
/// change. Never stored on the device or the server.
final class BookFilterNotifierProvider
    extends $NotifierProvider<BookFilterNotifier, BookFilter> {
  /// The search and filters of the book in this session ([BookFilter]): by
  /// default none. Back to none when another household opens and when the
  /// user goes to a destination other than the book (the shell clears it);
  /// kept when the view, the range, the orientation or the window size
  /// change. Never stored on the device or the server.
  BookFilterNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookFilterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookFilterNotifierHash();

  @$internal
  @override
  BookFilterNotifier create() => BookFilterNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookFilter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookFilter>(value),
    );
  }
}

String _$bookFilterNotifierHash() =>
    r'ec9ec2c5a9ac92f713c0876a3b70193d6df0c504';

/// The search and filters of the book in this session ([BookFilter]): by
/// default none. Back to none when another household opens and when the
/// user goes to a destination other than the book (the shell clears it);
/// kept when the view, the range, the orientation or the window size
/// change. Never stored on the device or the server.

abstract class _$BookFilterNotifier extends $Notifier<BookFilter> {
  BookFilter build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookFilter, BookFilter>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookFilter, BookFilter>,
              BookFilter,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The statement of the one account the book is filtered on (the account
/// card of S14, [accountStatement]), over the days of the results
/// ([BookFilter.effectiveRange]) and ignoring the other conditions, so it
/// matches the account's own details (S26). `null` unless the account chip
/// holds exactly one live account and no type, and while the book is not
/// loaded.

@ProviderFor(bookAccountStatement)
final bookAccountStatementProvider = BookAccountStatementProvider._();

/// The statement of the one account the book is filtered on (the account
/// card of S14, [accountStatement]), over the days of the results
/// ([BookFilter.effectiveRange]) and ignoring the other conditions, so it
/// matches the account's own details (S26). `null` unless the account chip
/// holds exactly one live account and no type, and while the book is not
/// loaded.

final class BookAccountStatementProvider
    extends
        $FunctionalProvider<
          AccountStatement?,
          AccountStatement?,
          AccountStatement?
        >
    with $Provider<AccountStatement?> {
  /// The statement of the one account the book is filtered on (the account
  /// card of S14, [accountStatement]), over the days of the results
  /// ([BookFilter.effectiveRange]) and ignoring the other conditions, so it
  /// matches the account's own details (S26). `null` unless the account chip
  /// holds exactly one live account and no type, and while the book is not
  /// loaded.
  BookAccountStatementProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookAccountStatementProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookAccountStatementHash();

  @$internal
  @override
  $ProviderElement<AccountStatement?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AccountStatement? create(Ref ref) {
    return bookAccountStatement(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountStatement? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountStatement?>(value),
    );
  }
}

String _$bookAccountStatementHash() =>
    r'd701b4fcd162b46e576566263bdecaa01442dbfc';

/// The [homeRecentCount] newest rows of the open household's book (Home
/// "Giao dịch gần đây", [book_days.recentEntries]); `null` while the
/// ledger is on its first load ([isLedgerLoading]).

@ProviderFor(recentEntries)
final recentEntriesProvider = RecentEntriesProvider._();

/// The [homeRecentCount] newest rows of the open household's book (Home
/// "Giao dịch gần đây", [book_days.recentEntries]); `null` while the
/// ledger is on its first load ([isLedgerLoading]).

final class RecentEntriesProvider
    extends
        $FunctionalProvider<
          List<BookEntry>?,
          List<BookEntry>?,
          List<BookEntry>?
        >
    with $Provider<List<BookEntry>?> {
  /// The [homeRecentCount] newest rows of the open household's book (Home
  /// "Giao dịch gần đây", [book_days.recentEntries]); `null` while the
  /// ledger is on its first load ([isLedgerLoading]).
  RecentEntriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentEntriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentEntriesHash();

  @$internal
  @override
  $ProviderElement<List<BookEntry>?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<BookEntry>? create(Ref ref) {
    return recentEntries(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<BookEntry>? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<BookEntry>?>(value),
    );
  }
}

String _$recentEntriesHash() => r'61739573db6ed85e2ac82e9dfc7f8ad0f3d59981';

/// The ledger snapshot of the open household, empty while there is none.

@ProviderFor(bookSnapshot)
final bookSnapshotProvider = BookSnapshotProvider._();

/// The ledger snapshot of the open household, empty while there is none.

final class BookSnapshotProvider
    extends $FunctionalProvider<LedgerSnapshot, LedgerSnapshot, LedgerSnapshot>
    with $Provider<LedgerSnapshot> {
  /// The ledger snapshot of the open household, empty while there is none.
  BookSnapshotProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookSnapshotProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookSnapshotHash();

  @$internal
  @override
  $ProviderElement<LedgerSnapshot> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LedgerSnapshot create(Ref ref) {
    return bookSnapshot(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LedgerSnapshot value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LedgerSnapshot>(value),
    );
  }
}

String _$bookSnapshotHash() => r'880187b237b8f80dea7fc55d5e6c293a2799d476';

/// The expense of each account over the range of the book (its "Tổng
/// kết", [expenseByAccount]): empty while there is no household shown or
/// the ledger is on its first load. Read only from the household's single
/// ledger, never its own query.

@ProviderFor(bookAccountExpenses)
final bookAccountExpensesProvider = BookAccountExpensesProvider._();

/// The expense of each account over the range of the book (its "Tổng
/// kết", [expenseByAccount]): empty while there is no household shown or
/// the ledger is on its first load. Read only from the household's single
/// ledger, never its own query.

final class BookAccountExpensesProvider
    extends
        $FunctionalProvider<
          List<AccountExpense>,
          List<AccountExpense>,
          List<AccountExpense>
        >
    with $Provider<List<AccountExpense>> {
  /// The expense of each account over the range of the book (its "Tổng
  /// kết", [expenseByAccount]): empty while there is no household shown or
  /// the ledger is on its first load. Read only from the household's single
  /// ledger, never its own query.
  BookAccountExpensesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookAccountExpensesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookAccountExpensesHash();

  @$internal
  @override
  $ProviderElement<List<AccountExpense>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<AccountExpense> create(Ref ref) {
    return bookAccountExpenses(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<AccountExpense> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<AccountExpense>>(value),
    );
  }
}

String _$bookAccountExpensesHash() =>
    r'34716f506f53dfd276a98d9bbc1eccfa267b4bed';

/// The name of every member document of the current household by uid
/// (`null` for a member without a name), whatever the member's status, so
/// a member who left keeps their name on their transactions (FR-6):
/// loading until the members are read, then every change.

@ProviderFor(memberNames)
final memberNamesProvider = MemberNamesProvider._();

/// The name of every member document of the current household by uid
/// (`null` for a member without a name), whatever the member's status, so
/// a member who left keeps their name on their transactions (FR-6):
/// loading until the members are read, then every change.

final class MemberNamesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, String?>>,
          Map<String, String?>,
          Stream<Map<String, String?>>
        >
    with
        $FutureModifier<Map<String, String?>>,
        $StreamProvider<Map<String, String?>> {
  /// The name of every member document of the current household by uid
  /// (`null` for a member without a name), whatever the member's status, so
  /// a member who left keeps their name on their transactions (FR-6):
  /// loading until the members are read, then every change.
  MemberNamesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'memberNamesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$memberNamesHash();

  @$internal
  @override
  $StreamProviderElement<Map<String, String?>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Map<String, String?>> create(Ref ref) {
    return memberNames(ref);
  }
}

String _$memberNamesHash() => r'a69162b34a43b5772110c16c1fe56425fa167143';

/// The name of the member of every membership of the current household by
/// `membership_id` (`null` for a member without a name), whatever the
/// member's status, so the private fund of another member reads "Quỹ riêng
/// của `tên`" (Story 6.3): loading until the members are read, then every
/// change. Past memberships of a member who joined again count too
/// ([fundOwnerNamesOf], Story 6.6), so old transfers keep the name. A
/// member document without any membership is left out.

@ProviderFor(fundOwnerNames)
final fundOwnerNamesProvider = FundOwnerNamesProvider._();

/// The name of the member of every membership of the current household by
/// `membership_id` (`null` for a member without a name), whatever the
/// member's status, so the private fund of another member reads "Quỹ riêng
/// của `tên`" (Story 6.3): loading until the members are read, then every
/// change. Past memberships of a member who joined again count too
/// ([fundOwnerNamesOf], Story 6.6), so old transfers keep the name. A
/// member document without any membership is left out.

final class FundOwnerNamesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, String?>>,
          Map<String, String?>,
          Stream<Map<String, String?>>
        >
    with
        $FutureModifier<Map<String, String?>>,
        $StreamProvider<Map<String, String?>> {
  /// The name of the member of every membership of the current household by
  /// `membership_id` (`null` for a member without a name), whatever the
  /// member's status, so the private fund of another member reads "Quỹ riêng
  /// của `tên`" (Story 6.3): loading until the members are read, then every
  /// change. Past memberships of a member who joined again count too
  /// ([fundOwnerNamesOf], Story 6.6), so old transfers keep the name. A
  /// member document without any membership is left out.
  FundOwnerNamesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'fundOwnerNamesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$fundOwnerNamesHash();

  @$internal
  @override
  $StreamProviderElement<Map<String, String?>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Map<String, String?>> create(Ref ref) {
    return fundOwnerNames(ref);
  }
}

String _$fundOwnerNamesHash() => r'cc50ea89eec4779183ec48d2d47a239d03dd9444';

/// The IDs of the documents of the current household that wait to sync on
/// this device (the outbox, AD-20): empty while nothing waits, while the
/// changes load, and for documents written on another device.

@ProviderFor(pendingIds)
final pendingIdsProvider = PendingIdsProvider._();

/// The IDs of the documents of the current household that wait to sync on
/// this device (the outbox, AD-20): empty while nothing waits, while the
/// changes load, and for documents written on another device.

final class PendingIdsProvider
    extends $FunctionalProvider<Set<String>, Set<String>, Set<String>>
    with $Provider<Set<String>> {
  /// The IDs of the documents of the current household that wait to sync on
  /// this device (the outbox, AD-20): empty while nothing waits, while the
  /// changes load, and for documents written on another device.
  PendingIdsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingIdsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingIdsHash();

  @$internal
  @override
  $ProviderElement<Set<String>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Set<String> create(Ref ref) {
    return pendingIds(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<String>>(value),
    );
  }
}

String _$pendingIdsHash() => r'3d87a2638a2923cb5376825d2a795d0085985468';
