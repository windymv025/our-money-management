// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'accounts_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether S24 shows its "Sắp xếp" mode (drag handles and Lên / Xuống
/// buttons). The menu on the top bar turns it on, "Xong" turns it off; it
/// resets when S24 closes.

@ProviderFor(MoneyAccountsReordering)
final moneyAccountsReorderingProvider = MoneyAccountsReorderingProvider._();

/// Whether S24 shows its "Sắp xếp" mode (drag handles and Lên / Xuống
/// buttons). The menu on the top bar turns it on, "Xong" turns it off; it
/// resets when S24 closes.
final class MoneyAccountsReorderingProvider
    extends $NotifierProvider<MoneyAccountsReordering, bool> {
  /// Whether S24 shows its "Sắp xếp" mode (drag handles and Lên / Xuống
  /// buttons). The menu on the top bar turns it on, "Xong" turns it off; it
  /// resets when S24 closes.
  MoneyAccountsReorderingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'moneyAccountsReorderingProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$moneyAccountsReorderingHash();

  @$internal
  @override
  MoneyAccountsReordering create() => MoneyAccountsReordering();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$moneyAccountsReorderingHash() =>
    r'adc8c0f998cbff2a0d338d0137c612e54a801d5e';

/// Whether S24 shows its "Sắp xếp" mode (drag handles and Lên / Xuống
/// buttons). The menu on the top bar turns it on, "Xong" turns it off; it
/// resets when S24 closes.

abstract class _$MoneyAccountsReordering extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Whether the `net-worth-chart` of S24 is open, kept for the session
/// (Story 4.18, UX-DR440): collapsed to its summary row until opened.

@ProviderFor(NetWorthChartOpen)
final netWorthChartOpenProvider = NetWorthChartOpenProvider._();

/// Whether the `net-worth-chart` of S24 is open, kept for the session
/// (Story 4.18, UX-DR440): collapsed to its summary row until opened.
final class NetWorthChartOpenProvider
    extends $NotifierProvider<NetWorthChartOpen, bool> {
  /// Whether the `net-worth-chart` of S24 is open, kept for the session
  /// (Story 4.18, UX-DR440): collapsed to its summary row until opened.
  NetWorthChartOpenProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'netWorthChartOpenProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$netWorthChartOpenHash();

  @$internal
  @override
  NetWorthChartOpen create() => NetWorthChartOpen();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$netWorthChartOpenHash() => r'4e33309f5d85bd9b5dc5bd1d606d7fdd55ba1938';

/// Whether the `net-worth-chart` of S24 is open, kept for the session
/// (Story 4.18, UX-DR440): collapsed to its summary row until opened.

abstract class _$NetWorthChartOpen extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
