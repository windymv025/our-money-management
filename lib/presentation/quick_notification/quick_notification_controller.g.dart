// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quick_notification_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the user may have the notification: this platform has one, and
/// they may record (the owner or a Recorder; a viewer and a locked Recorder
/// record nothing, Story 12.6). `null` while
/// the household or the role is not known yet, also when it cannot be read.

@ProviderFor(quickNotificationAvailable)
final quickNotificationAvailableProvider =
    QuickNotificationAvailableProvider._();

/// Whether the user may have the notification: this platform has one, and
/// they may record (the owner or a Recorder; a viewer and a locked Recorder
/// record nothing, Story 12.6). `null` while
/// the household or the role is not known yet, also when it cannot be read.

final class QuickNotificationAvailableProvider
    extends $FunctionalProvider<bool?, bool?, bool?>
    with $Provider<bool?> {
  /// Whether the user may have the notification: this platform has one, and
  /// they may record (the owner or a Recorder; a viewer and a locked Recorder
  /// record nothing, Story 12.6). `null` while
  /// the household or the role is not known yet, also when it cannot be read.
  QuickNotificationAvailableProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quickNotificationAvailableProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quickNotificationAvailableHash();

  @$internal
  @override
  $ProviderElement<bool?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool? create(Ref ref) {
    return quickNotificationAvailable(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool?>(value),
    );
  }
}

String _$quickNotificationAvailableHash() =>
    r'fe727c013408f29c3604063cf171f88381e0de22';

/// The queue of the reconciler.

@ProviderFor(quickNotificationQueue)
final quickNotificationQueueProvider = QuickNotificationQueueProvider._();

/// The queue of the reconciler.

final class QuickNotificationQueueProvider
    extends
        $FunctionalProvider<
          NotificationQueue,
          NotificationQueue,
          NotificationQueue
        >
    with $Provider<NotificationQueue> {
  /// The queue of the reconciler.
  QuickNotificationQueueProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quickNotificationQueueProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quickNotificationQueueHash();

  @$internal
  @override
  $ProviderElement<NotificationQueue> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NotificationQueue create(Ref ref) {
    return quickNotificationQueue(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NotificationQueue value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NotificationQueue>(value),
    );
  }
}

String _$quickNotificationQueueHash() =>
    r'800894683a921db553ff3d9d509b698064f8a6a8';

/// Keeps the notification in line with the switch (Story 12.6): shown again
/// when the app opens or the language changes while it is on and the system
/// allows it; removed, and the switch turned off, when nobody is signed in,
/// there is no household, or the role is Viewer. It waits while the role is
/// not known.
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(quickNotificationReconciler)
final quickNotificationReconcilerProvider =
    QuickNotificationReconcilerProvider._();

/// Keeps the notification in line with the switch (Story 12.6): shown again
/// when the app opens or the language changes while it is on and the system
/// allows it; removed, and the switch turned off, when nobody is signed in,
/// there is no household, or the role is Viewer. It waits while the role is
/// not known.
///
/// Watched by the root widget, so it lives as long as the app.

final class QuickNotificationReconcilerProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Keeps the notification in line with the switch (Story 12.6): shown again
  /// when the app opens or the language changes while it is on and the system
  /// allows it; removed, and the switch turned off, when nobody is signed in,
  /// there is no household, or the role is Viewer. It waits while the role is
  /// not known.
  ///
  /// Watched by the root widget, so it lives as long as the app.
  QuickNotificationReconcilerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quickNotificationReconcilerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quickNotificationReconcilerHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return quickNotificationReconciler(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$quickNotificationReconcilerHash() =>
    r'91ace0d9e27aac299451b379efa9839ca11f92e6';

/// Turns the quick-record notification on or off, from S34 (Story 12.6).
///
/// Turning it on asks for the notification permission once, through the
/// reminder's flow (Story 12.2); a refusal, or a blocked channel, leaves it
/// off, sets [QuickNotificationUiState.denied] and never asks again by
/// itself. A switch that was on while the system has since blocked the
/// notification shows off with the reason.

@ProviderFor(QuickNotificationController)
final quickNotificationControllerProvider =
    QuickNotificationControllerProvider._();

/// Turns the quick-record notification on or off, from S34 (Story 12.6).
///
/// Turning it on asks for the notification permission once, through the
/// reminder's flow (Story 12.2); a refusal, or a blocked channel, leaves it
/// off, sets [QuickNotificationUiState.denied] and never asks again by
/// itself. A switch that was on while the system has since blocked the
/// notification shows off with the reason.
final class QuickNotificationControllerProvider
    extends
        $NotifierProvider<
          QuickNotificationController,
          QuickNotificationUiState
        > {
  /// Turns the quick-record notification on or off, from S34 (Story 12.6).
  ///
  /// Turning it on asks for the notification permission once, through the
  /// reminder's flow (Story 12.2); a refusal, or a blocked channel, leaves it
  /// off, sets [QuickNotificationUiState.denied] and never asks again by
  /// itself. A switch that was on while the system has since blocked the
  /// notification shows off with the reason.
  QuickNotificationControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quickNotificationControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quickNotificationControllerHash();

  @$internal
  @override
  QuickNotificationController create() => QuickNotificationController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(QuickNotificationUiState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<QuickNotificationUiState>(value),
    );
  }
}

String _$quickNotificationControllerHash() =>
    r'7e22861404b3d25bae7ac0f3cd446938e3eb3549';

/// Turns the quick-record notification on or off, from S34 (Story 12.6).
///
/// Turning it on asks for the notification permission once, through the
/// reminder's flow (Story 12.2); a refusal, or a blocked channel, leaves it
/// off, sets [QuickNotificationUiState.denied] and never asks again by
/// itself. A switch that was on while the system has since blocked the
/// notification shows off with the reason.

abstract class _$QuickNotificationController
    extends $Notifier<QuickNotificationUiState> {
  QuickNotificationUiState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<QuickNotificationUiState, QuickNotificationUiState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<QuickNotificationUiState, QuickNotificationUiState>,
              QuickNotificationUiState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
