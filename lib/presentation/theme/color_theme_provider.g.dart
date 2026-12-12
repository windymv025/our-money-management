// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'color_theme_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The colour theme the app is built from: the user's `theme_scheme`, or
/// deepBlue when none was chosen, the name is not known, or it is a paid
/// theme the user may not use. The stored value is never changed here.

@ProviderFor(appColorTheme)
final appColorThemeProvider = AppColorThemeProvider._();

/// The colour theme the app is built from: the user's `theme_scheme`, or
/// deepBlue when none was chosen, the name is not known, or it is a paid
/// theme the user may not use. The stored value is never changed here.

final class AppColorThemeProvider
    extends $FunctionalProvider<FlexScheme, FlexScheme, FlexScheme>
    with $Provider<FlexScheme> {
  /// The colour theme the app is built from: the user's `theme_scheme`, or
  /// deepBlue when none was chosen, the name is not known, or it is a paid
  /// theme the user may not use. The stored value is never changed here.
  AppColorThemeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appColorThemeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appColorThemeHash();

  @$internal
  @override
  $ProviderElement<FlexScheme> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FlexScheme create(Ref ref) {
    return appColorTheme(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FlexScheme value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FlexScheme>(value),
    );
  }
}

String _$appColorThemeHash() => r'4f152dd5d801e068095410eedd42686ab21e8a0c';

/// The Income and Expense colours the app shows: the user's
/// `income_expense_colors`, or the default pair when none was chosen or the
/// id is not known. The stored value is never changed here.

@ProviderFor(appIncomeExpensePair)
final appIncomeExpensePairProvider = AppIncomeExpensePairProvider._();

/// The Income and Expense colours the app shows: the user's
/// `income_expense_colors`, or the default pair when none was chosen or the
/// id is not known. The stored value is never changed here.

final class AppIncomeExpensePairProvider
    extends
        $FunctionalProvider<
          IncomeExpensePair,
          IncomeExpensePair,
          IncomeExpensePair
        >
    with $Provider<IncomeExpensePair> {
  /// The Income and Expense colours the app shows: the user's
  /// `income_expense_colors`, or the default pair when none was chosen or the
  /// id is not known. The stored value is never changed here.
  AppIncomeExpensePairProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appIncomeExpensePairProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appIncomeExpensePairHash();

  @$internal
  @override
  $ProviderElement<IncomeExpensePair> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  IncomeExpensePair create(Ref ref) {
    return appIncomeExpensePair(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(IncomeExpensePair value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<IncomeExpensePair>(value),
    );
  }
}

String _$appIncomeExpensePairHash() =>
    r'8f7823ff2136ba700cd1d5fbdad33d872e13fb9f';
