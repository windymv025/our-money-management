// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reports_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The top tab of the reports in this session: "Báo cáo" by default. Back to
/// it when another household opens. Kept while the app runs, never stored;
/// the story "after an import" sets it to the budget tab to open it.

@ProviderFor(ReportsPrimary)
final reportsPrimaryProvider = ReportsPrimaryProvider._();

/// The top tab of the reports in this session: "Báo cáo" by default. Back to
/// it when another household opens. Kept while the app runs, never stored;
/// the story "after an import" sets it to the budget tab to open it.
final class ReportsPrimaryProvider
    extends $NotifierProvider<ReportsPrimary, ReportsPrimaryTab> {
  /// The top tab of the reports in this session: "Báo cáo" by default. Back to
  /// it when another household opens. Kept while the app runs, never stored;
  /// the story "after an import" sets it to the budget tab to open it.
  ReportsPrimaryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reportsPrimaryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reportsPrimaryHash();

  @$internal
  @override
  ReportsPrimary create() => ReportsPrimary();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReportsPrimaryTab value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReportsPrimaryTab>(value),
    );
  }
}

String _$reportsPrimaryHash() => r'1623fe4a7ffdd8a3777b84d693f9c0378dd3c8b3';

/// The top tab of the reports in this session: "Báo cáo" by default. Back to
/// it when another household opens. Kept while the app runs, never stored;
/// the story "after an import" sets it to the budget tab to open it.

abstract class _$ReportsPrimary extends $Notifier<ReportsPrimaryTab> {
  ReportsPrimaryTab build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReportsPrimaryTab, ReportsPrimaryTab>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReportsPrimaryTab, ReportsPrimaryTab>,
              ReportsPrimaryTab,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The choice of the reports in this session ([ReportsChoice]): by default
/// the expense by category of the period of today, balance adjustments
/// counted. Back to the default when another household opens. Kept while
/// the app runs (when the user leaves the reports and comes back), never
/// stored, and apart from the book's range.

@ProviderFor(ReportsSelection)
final reportsSelectionProvider = ReportsSelectionProvider._();

/// The choice of the reports in this session ([ReportsChoice]): by default
/// the expense by category of the period of today, balance adjustments
/// counted. Back to the default when another household opens. Kept while
/// the app runs (when the user leaves the reports and comes back), never
/// stored, and apart from the book's range.
final class ReportsSelectionProvider
    extends $NotifierProvider<ReportsSelection, ReportsChoice> {
  /// The choice of the reports in this session ([ReportsChoice]): by default
  /// the expense by category of the period of today, balance adjustments
  /// counted. Back to the default when another household opens. Kept while
  /// the app runs (when the user leaves the reports and comes back), never
  /// stored, and apart from the book's range.
  ReportsSelectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reportsSelectionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reportsSelectionHash();

  @$internal
  @override
  ReportsSelection create() => ReportsSelection();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReportsChoice value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReportsChoice>(value),
    );
  }
}

String _$reportsSelectionHash() => r'c34bbd71587f523e6c9494651b6ba5272a1ce69a';

/// The choice of the reports in this session ([ReportsChoice]): by default
/// the expense by category of the period of today, balance adjustments
/// counted. Back to the default when another household opens. Kept while
/// the app runs (when the user leaves the reports and comes back), never
/// stored, and apart from the book's range.

abstract class _$ReportsSelection extends $Notifier<ReportsChoice> {
  ReportsChoice build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReportsChoice, ReportsChoice>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReportsChoice, ReportsChoice>,
              ReportsChoice,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The reports of the current household (S16): the range of the session's
/// choice ([reportsSelectionProvider], by default the period of today),
/// computed from the household's period start day and first day of the
/// week and the app clock ([reportsRangeOf]); its expense and income by
/// category ([categoryBreakdown], with subcategories as the household's
/// setting "Danh mục con" says), by account ([accountBreakdown]) and by
/// creator ([creatorBreakdown]), and its [fundFlows], all with balance
/// adjustments left out when the session's choice says so; `null` while
/// there is no household shown. Not loaded while the ledger is on its first
/// load ([isLedgerLoading]). Read only from the household's single ledger
/// ([ledgerStateProvider]), never its own query.

@ProviderFor(reportsView)
final reportsViewProvider = ReportsViewProvider._();

/// The reports of the current household (S16): the range of the session's
/// choice ([reportsSelectionProvider], by default the period of today),
/// computed from the household's period start day and first day of the
/// week and the app clock ([reportsRangeOf]); its expense and income by
/// category ([categoryBreakdown], with subcategories as the household's
/// setting "Danh mục con" says), by account ([accountBreakdown]) and by
/// creator ([creatorBreakdown]), and its [fundFlows], all with balance
/// adjustments left out when the session's choice says so; `null` while
/// there is no household shown. Not loaded while the ledger is on its first
/// load ([isLedgerLoading]). Read only from the household's single ledger
/// ([ledgerStateProvider]), never its own query.

final class ReportsViewProvider
    extends $FunctionalProvider<ReportsView?, ReportsView?, ReportsView?>
    with $Provider<ReportsView?> {
  /// The reports of the current household (S16): the range of the session's
  /// choice ([reportsSelectionProvider], by default the period of today),
  /// computed from the household's period start day and first day of the
  /// week and the app clock ([reportsRangeOf]); its expense and income by
  /// category ([categoryBreakdown], with subcategories as the household's
  /// setting "Danh mục con" says), by account ([accountBreakdown]) and by
  /// creator ([creatorBreakdown]), and its [fundFlows], all with balance
  /// adjustments left out when the session's choice says so; `null` while
  /// there is no household shown. Not loaded while the ledger is on its first
  /// load ([isLedgerLoading]). Read only from the household's single ledger
  /// ([ledgerStateProvider]), never its own query.
  ReportsViewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reportsViewProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reportsViewHash();

  @$internal
  @override
  $ProviderElement<ReportsView?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ReportsView? create(Ref ref) {
    return reportsView(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReportsView? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReportsView?>(value),
    );
  }
}

String _$reportsViewHash() => r'c15802a35d771aad45d83954aaa6f2ce1d73679c';
