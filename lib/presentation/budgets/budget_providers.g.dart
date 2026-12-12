// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'budget_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The period the Ngân sách tab shows in this session, as a day it holds
/// (`null` for the period of today). Only a day is kept, never the bounds of
/// the period: they follow the household's period start day. Back to today's
/// period when another household opens; never stored.

@ProviderFor(BudgetPeriodChoice)
final budgetPeriodChoiceProvider = BudgetPeriodChoiceProvider._();

/// The period the Ngân sách tab shows in this session, as a day it holds
/// (`null` for the period of today). Only a day is kept, never the bounds of
/// the period: they follow the household's period start day. Back to today's
/// period when another household opens; never stored.
final class BudgetPeriodChoiceProvider
    extends $NotifierProvider<BudgetPeriodChoice, CalendarDay?> {
  /// The period the Ngân sách tab shows in this session, as a day it holds
  /// (`null` for the period of today). Only a day is kept, never the bounds of
  /// the period: they follow the household's period start day. Back to today's
  /// period when another household opens; never stored.
  BudgetPeriodChoiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'budgetPeriodChoiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$budgetPeriodChoiceHash();

  @$internal
  @override
  BudgetPeriodChoice create() => BudgetPeriodChoice();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CalendarDay? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CalendarDay?>(value),
    );
  }
}

String _$budgetPeriodChoiceHash() =>
    r'b16bece7270453901f1a2e0f4fe1f5a22b9d7eca';

/// The period the Ngân sách tab shows in this session, as a day it holds
/// (`null` for the period of today). Only a day is kept, never the bounds of
/// the period: they follow the household's period start day. Back to today's
/// period when another household opens; never stored.

abstract class _$BudgetPeriodChoice extends $Notifier<CalendarDay?> {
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

/// The budgets against the spend for the period the Ngân sách tab shows;
/// `null` while there is no household shown. The spend follows the reports'
/// switch "Loại Giao dịch điều chỉnh". Read only from the household's single
/// ledger, never its own query.

@ProviderFor(budgetView)
final budgetViewProvider = BudgetViewProvider._();

/// The budgets against the spend for the period the Ngân sách tab shows;
/// `null` while there is no household shown. The spend follows the reports'
/// switch "Loại Giao dịch điều chỉnh". Read only from the household's single
/// ledger, never its own query.

final class BudgetViewProvider
    extends $FunctionalProvider<BudgetView?, BudgetView?, BudgetView?>
    with $Provider<BudgetView?> {
  /// The budgets against the spend for the period the Ngân sách tab shows;
  /// `null` while there is no household shown. The spend follows the reports'
  /// switch "Loại Giao dịch điều chỉnh". Read only from the household's single
  /// ledger, never its own query.
  BudgetViewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'budgetViewProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$budgetViewHash();

  @$internal
  @override
  $ProviderElement<BudgetView?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BudgetView? create(Ref ref) {
    return budgetView(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BudgetView? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BudgetView?>(value),
    );
  }
}

String _$budgetViewHash() => r'a7954b36c9d86040cc8bd7b8535b95b45ecd9b2f';

/// The budgets against the spend for the range of the book, for its "Tổng
/// kết": only while that range is a period ([ReportRangeKind.period]);
/// `null` otherwise, while the book is not loaded and when no category has a
/// budget. Follows the reports' switch "Loại Giao dịch điều chỉnh".

@ProviderFor(bookBudgetProgress)
final bookBudgetProgressProvider = BookBudgetProgressProvider._();

/// The budgets against the spend for the range of the book, for its "Tổng
/// kết": only while that range is a period ([ReportRangeKind.period]);
/// `null` otherwise, while the book is not loaded and when no category has a
/// budget. Follows the reports' switch "Loại Giao dịch điều chỉnh".

final class BookBudgetProgressProvider
    extends
        $FunctionalProvider<BudgetProgress?, BudgetProgress?, BudgetProgress?>
    with $Provider<BudgetProgress?> {
  /// The budgets against the spend for the range of the book, for its "Tổng
  /// kết": only while that range is a period ([ReportRangeKind.period]);
  /// `null` otherwise, while the book is not loaded and when no category has a
  /// budget. Follows the reports' switch "Loại Giao dịch điều chỉnh".
  BookBudgetProgressProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookBudgetProgressProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookBudgetProgressHash();

  @$internal
  @override
  $ProviderElement<BudgetProgress?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BudgetProgress? create(Ref ref) {
    return bookBudgetProgress(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BudgetProgress? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BudgetProgress?>(value),
    );
  }
}

String _$bookBudgetProgressHash() =>
    r'6604fe16db6979fc98150ef34385924a26c2cd13';
