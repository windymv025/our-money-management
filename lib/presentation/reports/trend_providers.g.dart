// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'trend_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The period the Xu hướng tab ends with in this session, as a day it holds
/// (`null` for the period of today). Only a day is kept, never the bounds of
/// the period: they follow the household's period start day. Back to today's
/// period when another household opens; never stored. Apart from the range
/// of the Báo cáo tab.

@ProviderFor(TrendPeriodChoice)
final trendPeriodChoiceProvider = TrendPeriodChoiceProvider._();

/// The period the Xu hướng tab ends with in this session, as a day it holds
/// (`null` for the period of today). Only a day is kept, never the bounds of
/// the period: they follow the household's period start day. Back to today's
/// period when another household opens; never stored. Apart from the range
/// of the Báo cáo tab.
final class TrendPeriodChoiceProvider
    extends $NotifierProvider<TrendPeriodChoice, CalendarDay?> {
  /// The period the Xu hướng tab ends with in this session, as a day it holds
  /// (`null` for the period of today). Only a day is kept, never the bounds of
  /// the period: they follow the household's period start day. Back to today's
  /// period when another household opens; never stored. Apart from the range
  /// of the Báo cáo tab.
  TrendPeriodChoiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'trendPeriodChoiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$trendPeriodChoiceHash();

  @$internal
  @override
  TrendPeriodChoice create() => TrendPeriodChoice();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CalendarDay? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CalendarDay?>(value),
    );
  }
}

String _$trendPeriodChoiceHash() => r'a5641adefe8863a1d78c6f5a54d3578de3698154';

/// The period the Xu hướng tab ends with in this session, as a day it holds
/// (`null` for the period of today). Only a day is kept, never the bounds of
/// the period: they follow the household's period start day. Back to today's
/// period when another household opens; never stored. Apart from the range
/// of the Báo cáo tab.

abstract class _$TrendPeriodChoice extends $Notifier<CalendarDay?> {
  CalendarDay? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CalendarDay?, CalendarDay?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CalendarDay?, CalendarDay?>,
              CalendarDay?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The top-level category the Xu hướng tab is filtered to in this session, or
/// `null` for the income and the expense of everything. Set from a row of
/// the Báo cáo tab; back to `null` when another household opens.

@ProviderFor(ReportsTrendCategory)
final reportsTrendCategoryProvider = ReportsTrendCategoryProvider._();

/// The top-level category the Xu hướng tab is filtered to in this session, or
/// `null` for the income and the expense of everything. Set from a row of
/// the Báo cáo tab; back to `null` when another household opens.
final class ReportsTrendCategoryProvider
    extends $NotifierProvider<ReportsTrendCategory, String?> {
  /// The top-level category the Xu hướng tab is filtered to in this session, or
  /// `null` for the income and the expense of everything. Set from a row of
  /// the Báo cáo tab; back to `null` when another household opens.
  ReportsTrendCategoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reportsTrendCategoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reportsTrendCategoryHash();

  @$internal
  @override
  ReportsTrendCategory create() => ReportsTrendCategory();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$reportsTrendCategoryHash() =>
    r'd70e77313c72440e0968eb640ab032c9f6d377e7';

/// The top-level category the Xu hướng tab is filtered to in this session, or
/// `null` for the income and the expense of everything. Set from a row of
/// the Báo cáo tab; back to `null` when another household opens.

abstract class _$ReportsTrendCategory extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String?, String?>,
              String?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The trend the Xu hướng tab shows; `null` while there is no household
/// shown. Follows the reports' switch "Loại Giao dịch điều chỉnh". Read only
/// from the household's single ledger, never its own query.

@ProviderFor(trendView)
final trendViewProvider = TrendViewProvider._();

/// The trend the Xu hướng tab shows; `null` while there is no household
/// shown. Follows the reports' switch "Loại Giao dịch điều chỉnh". Read only
/// from the household's single ledger, never its own query.

final class TrendViewProvider
    extends $FunctionalProvider<TrendView?, TrendView?, TrendView?>
    with $Provider<TrendView?> {
  /// The trend the Xu hướng tab shows; `null` while there is no household
  /// shown. Follows the reports' switch "Loại Giao dịch điều chỉnh". Read only
  /// from the household's single ledger, never its own query.
  TrendViewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'trendViewProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$trendViewHash();

  @$internal
  @override
  $ProviderElement<TrendView?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TrendView? create(Ref ref) {
    return trendView(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TrendView? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TrendView?>(value),
    );
  }
}

String _$trendViewHash() => r'd93fb1086a2288973f2f3b0c81dca420305c109e';
