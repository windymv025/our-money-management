// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_shortcuts_sync.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The queue of the sync.

@ProviderFor(appShortcutsQueue)
final appShortcutsQueueProvider = AppShortcutsQueueProvider._();

/// The queue of the sync.

final class AppShortcutsQueueProvider
    extends
        $FunctionalProvider<
          NotificationQueue,
          NotificationQueue,
          NotificationQueue
        >
    with $Provider<NotificationQueue> {
  /// The queue of the sync.
  AppShortcutsQueueProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appShortcutsQueueProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appShortcutsQueueHash();

  @$internal
  @override
  $ProviderElement<NotificationQueue> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NotificationQueue create(Ref ref) {
    return appShortcutsQueue(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NotificationQueue value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NotificationQueue>(value),
    );
  }
}

String _$appShortcutsQueueHash() => r'836632b29c00795f8ae603055fecf00c006f7abd';

/// Keeps the shortcuts of the app icon in line with the app (Story 12.8):
/// set while the user is signed in with a household and may record, and set
/// again when the language changes; removed on sign-out, on leaving the
/// household or deleting the account, and for a Viewer or a locked Recorder.
/// It waits while the role is not known. A shortcut already pinned to the
/// home screen cannot be removed; the gate of AD-28 answers its tap.
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(appShortcutsSync)
final appShortcutsSyncProvider = AppShortcutsSyncProvider._();

/// Keeps the shortcuts of the app icon in line with the app (Story 12.8):
/// set while the user is signed in with a household and may record, and set
/// again when the language changes; removed on sign-out, on leaving the
/// household or deleting the account, and for a Viewer or a locked Recorder.
/// It waits while the role is not known. A shortcut already pinned to the
/// home screen cannot be removed; the gate of AD-28 answers its tap.
///
/// Watched by the root widget, so it lives as long as the app.

final class AppShortcutsSyncProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Keeps the shortcuts of the app icon in line with the app (Story 12.8):
  /// set while the user is signed in with a household and may record, and set
  /// again when the language changes; removed on sign-out, on leaving the
  /// household or deleting the account, and for a Viewer or a locked Recorder.
  /// It waits while the role is not known. A shortcut already pinned to the
  /// home screen cannot be removed; the gate of AD-28 answers its tap.
  ///
  /// Watched by the root widget, so it lives as long as the app.
  AppShortcutsSyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appShortcutsSyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appShortcutsSyncHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return appShortcutsSync(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$appShortcutsSyncHash() => r'9a540a4a975fa0c376072322db79f3cfa643f155';

/// Whether the user may have the shortcuts: they may record (the owner or a
/// Recorder). `null` while the household or the role is not known yet.

@ProviderFor(shortcutsAvailable)
final shortcutsAvailableProvider = ShortcutsAvailableProvider._();

/// Whether the user may have the shortcuts: they may record (the owner or a
/// Recorder). `null` while the household or the role is not known yet.

final class ShortcutsAvailableProvider
    extends $FunctionalProvider<bool?, bool?, bool?>
    with $Provider<bool?> {
  /// Whether the user may have the shortcuts: they may record (the owner or a
  /// Recorder). `null` while the household or the role is not known yet.
  ShortcutsAvailableProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'shortcutsAvailableProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$shortcutsAvailableHash();

  @$internal
  @override
  $ProviderElement<bool?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool? create(Ref ref) {
    return shortcutsAvailable(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool?>(value),
    );
  }
}

String _$shortcutsAvailableHash() =>
    r'c2eabe7df9a89b2a2f8df11a660769c98b569878';
