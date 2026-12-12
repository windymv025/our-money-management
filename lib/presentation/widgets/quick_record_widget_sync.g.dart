// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quick_record_widget_sync.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Keeps the store of the quick-record widget in line with the app (Story
/// 12.4): written when the user may record and whenever the language, the
/// colour theme, the role or the first Mẫu change; emptied, so the widget
/// shows the app name only, when nobody is signed in or there is no
/// household.
///
/// Reads only what the signed-in user may see: the Mẫu of their own
/// `LedgerStore`. Watched by the root widget, so it lives as long as the app.

@ProviderFor(QuickRecordWidgetSync)
final quickRecordWidgetSyncProvider = QuickRecordWidgetSyncProvider._();

/// Keeps the store of the quick-record widget in line with the app (Story
/// 12.4): written when the user may record and whenever the language, the
/// colour theme, the role or the first Mẫu change; emptied, so the widget
/// shows the app name only, when nobody is signed in or there is no
/// household.
///
/// Reads only what the signed-in user may see: the Mẫu of their own
/// `LedgerStore`. Watched by the root widget, so it lives as long as the app.
final class QuickRecordWidgetSyncProvider
    extends $NotifierProvider<QuickRecordWidgetSync, void> {
  /// Keeps the store of the quick-record widget in line with the app (Story
  /// 12.4): written when the user may record and whenever the language, the
  /// colour theme, the role or the first Mẫu change; emptied, so the widget
  /// shows the app name only, when nobody is signed in or there is no
  /// household.
  ///
  /// Reads only what the signed-in user may see: the Mẫu of their own
  /// `LedgerStore`. Watched by the root widget, so it lives as long as the app.
  QuickRecordWidgetSyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quickRecordWidgetSyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quickRecordWidgetSyncHash();

  @$internal
  @override
  QuickRecordWidgetSync create() => QuickRecordWidgetSync();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$quickRecordWidgetSyncHash() =>
    r'771d17c1333e2e9775195178407e89a46b0c0696';

/// Keeps the store of the quick-record widget in line with the app (Story
/// 12.4): written when the user may record and whenever the language, the
/// colour theme, the role or the first Mẫu change; emptied, so the widget
/// shows the app name only, when nobody is signed in or there is no
/// household.
///
/// Reads only what the signed-in user may see: the Mẫu of their own
/// `LedgerStore`. Watched by the root widget, so it lives as long as the app.

abstract class _$QuickRecordWidgetSync extends $Notifier<void> {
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
