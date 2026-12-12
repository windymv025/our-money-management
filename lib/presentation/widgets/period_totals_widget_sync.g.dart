// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'period_totals_widget_sync.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Keeps the store of the Android Period totals widget in line with the app
/// (Story 12.5): written whenever the ledger, the Period, the language, the
/// colour theme or the app lock change, so the widget follows a transaction
/// from another device as soon as it syncs. Signing out empties it (the
/// quick-record widget sync and the sign-out clear every store).
///
/// Reads only what the signed-in user may see: their own `LedgerStore`, so
/// no one else's private fund. Watched by the root widget.

@ProviderFor(PeriodTotalsWidgetSync)
final periodTotalsWidgetSyncProvider = PeriodTotalsWidgetSyncProvider._();

/// Keeps the store of the Android Period totals widget in line with the app
/// (Story 12.5): written whenever the ledger, the Period, the language, the
/// colour theme or the app lock change, so the widget follows a transaction
/// from another device as soon as it syncs. Signing out empties it (the
/// quick-record widget sync and the sign-out clear every store).
///
/// Reads only what the signed-in user may see: their own `LedgerStore`, so
/// no one else's private fund. Watched by the root widget.
final class PeriodTotalsWidgetSyncProvider
    extends $NotifierProvider<PeriodTotalsWidgetSync, void> {
  /// Keeps the store of the Android Period totals widget in line with the app
  /// (Story 12.5): written whenever the ledger, the Period, the language, the
  /// colour theme or the app lock change, so the widget follows a transaction
  /// from another device as soon as it syncs. Signing out empties it (the
  /// quick-record widget sync and the sign-out clear every store).
  ///
  /// Reads only what the signed-in user may see: their own `LedgerStore`, so
  /// no one else's private fund. Watched by the root widget.
  PeriodTotalsWidgetSyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'periodTotalsWidgetSyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$periodTotalsWidgetSyncHash();

  @$internal
  @override
  PeriodTotalsWidgetSync create() => PeriodTotalsWidgetSync();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$periodTotalsWidgetSyncHash() =>
    r'7a9f6fab0ebc344681ed3273676aacbfb8d04408';

/// Keeps the store of the Android Period totals widget in line with the app
/// (Story 12.5): written whenever the ledger, the Period, the language, the
/// colour theme or the app lock change, so the widget follows a transaction
/// from another device as soon as it syncs. Signing out empties it (the
/// quick-record widget sync and the sign-out clear every store).
///
/// Reads only what the signed-in user may see: their own `LedgerStore`, so
/// no one else's private fund. Watched by the root widget.

abstract class _$PeriodTotalsWidgetSync extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
