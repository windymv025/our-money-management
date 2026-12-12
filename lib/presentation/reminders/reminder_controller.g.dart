// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reminder_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The ID of this device, kept on it.

@ProviderFor(deviceId)
final deviceIdProvider = DeviceIdProvider._();

/// The ID of this device, kept on it.

final class DeviceIdProvider
    extends $FunctionalProvider<AsyncValue<String>, String, FutureOr<String>>
    with $FutureModifier<String>, $FutureProvider<String> {
  /// The ID of this device, kept on it.
  DeviceIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deviceIdProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deviceIdHash();

  @$internal
  @override
  $FutureProviderElement<String> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String> create(Ref ref) {
    return deviceId(ref);
  }
}

String _$deviceIdHash() => r'affbc7de3957f5295844848310b73e5afac0746b';

/// The reminder of the signed-in user on this device: off while nobody is
/// signed in, loading until the device ID and the document are read, then
/// every change.

@ProviderFor(reminderSettings)
final reminderSettingsProvider = ReminderSettingsProvider._();

/// The reminder of the signed-in user on this device: off while nobody is
/// signed in, loading until the device ID and the document are read, then
/// every change.

final class ReminderSettingsProvider
    extends
        $FunctionalProvider<
          AsyncValue<ReminderSettings>,
          ReminderSettings,
          Stream<ReminderSettings>
        >
    with $FutureModifier<ReminderSettings>, $StreamProvider<ReminderSettings> {
  /// The reminder of the signed-in user on this device: off while nobody is
  /// signed in, loading until the device ID and the document are read, then
  /// every change.
  ReminderSettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderSettingsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderSettingsHash();

  @$internal
  @override
  $StreamProviderElement<ReminderSettings> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<ReminderSettings> create(Ref ref) {
    return reminderSettings(ref);
  }
}

String _$reminderSettingsHash() => r'cf9fde3d839deef85e5be410511c4238bc5da5d3';

/// Whether the user may see the reminder row: this platform has a reminder
/// (local on Android, Web Push on the web, or a web browser that shows why it
/// cannot), and they are the owner or a Recorder, a locked one too (a viewer
/// records nothing). `null` while that is not known yet.

@ProviderFor(reminderAvailable)
final reminderAvailableProvider = ReminderAvailableProvider._();

/// Whether the user may see the reminder row: this platform has a reminder
/// (local on Android, Web Push on the web, or a web browser that shows why it
/// cannot), and they are the owner or a Recorder, a locked one too (a viewer
/// records nothing). `null` while that is not known yet.

final class ReminderAvailableProvider
    extends $FunctionalProvider<bool?, bool?, bool?>
    with $Provider<bool?> {
  /// Whether the user may see the reminder row: this platform has a reminder
  /// (local on Android, Web Push on the web, or a web browser that shows why it
  /// cannot), and they are the owner or a Recorder, a locked one too (a viewer
  /// records nothing). `null` while that is not known yet.
  ReminderAvailableProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderAvailableProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderAvailableHash();

  @$internal
  @override
  $ProviderElement<bool?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool? create(Ref ref) {
    return reminderAvailable(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool?>(value),
    );
  }
}

String _$reminderAvailableHash() => r'77707fe7e12006e2898d45fac747be25ecd88ddd';

/// Keeps the scheduled reminder in line with the saved settings, so it is
/// scheduled again (never twice) when the app opens, the language, the time
/// or the role changes, and cancelled when it is turned off, the user signs
/// out or leaves the household, or may not record any more (FR-24).
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(reminderReconciler)
final reminderReconcilerProvider = ReminderReconcilerProvider._();

/// Keeps the scheduled reminder in line with the saved settings, so it is
/// scheduled again (never twice) when the app opens, the language, the time
/// or the role changes, and cancelled when it is turned off, the user signs
/// out or leaves the household, or may not record any more (FR-24).
///
/// Watched by the root widget, so it lives as long as the app.

final class ReminderReconcilerProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Keeps the scheduled reminder in line with the saved settings, so it is
  /// scheduled again (never twice) when the app opens, the language, the time
  /// or the role changes, and cancelled when it is turned off, the user signs
  /// out or leaves the household, or may not record any more (FR-24).
  ///
  /// Watched by the root widget, so it lives as long as the app.
  ReminderReconcilerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderReconcilerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderReconcilerHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return reminderReconciler(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$reminderReconcilerHash() =>
    r'03560064fd5c6195969eec80507cdf68b1b618bb';

/// Turns the reminder on or off and changes its time, from S34 (Story
/// 12.2).
///
/// Turning it on asks for the notification permission once; a refusal
/// leaves it off, sets [ReminderUiState.permissionDenied] and never asks
/// again by itself. A change schedules or cancels the local reminder first,
/// then saves it; a save that fails keeps the schedule. On the web (Story
/// 12.3) turning it on also registers this browser for Web Push and saves
/// its token and time zone with the settings, and turning it off drops the
/// token from the browser and from the document.

@ProviderFor(ReminderController)
final reminderControllerProvider = ReminderControllerProvider._();

/// Turns the reminder on or off and changes its time, from S34 (Story
/// 12.2).
///
/// Turning it on asks for the notification permission once; a refusal
/// leaves it off, sets [ReminderUiState.permissionDenied] and never asks
/// again by itself. A change schedules or cancels the local reminder first,
/// then saves it; a save that fails keeps the schedule. On the web (Story
/// 12.3) turning it on also registers this browser for Web Push and saves
/// its token and time zone with the settings, and turning it off drops the
/// token from the browser and from the document.
final class ReminderControllerProvider
    extends $NotifierProvider<ReminderController, ReminderUiState> {
  /// Turns the reminder on or off and changes its time, from S34 (Story
  /// 12.2).
  ///
  /// Turning it on asks for the notification permission once; a refusal
  /// leaves it off, sets [ReminderUiState.permissionDenied] and never asks
  /// again by itself. A change schedules or cancels the local reminder first,
  /// then saves it; a save that fails keeps the schedule. On the web (Story
  /// 12.3) turning it on also registers this browser for Web Push and saves
  /// its token and time zone with the settings, and turning it off drops the
  /// token from the browser and from the document.
  ReminderControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderControllerHash();

  @$internal
  @override
  ReminderController create() => ReminderController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReminderUiState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReminderUiState>(value),
    );
  }
}

String _$reminderControllerHash() =>
    r'd5fa2e422ab64d8e19e23a525f1a55fb8402a412';

/// Turns the reminder on or off and changes its time, from S34 (Story
/// 12.2).
///
/// Turning it on asks for the notification permission once; a refusal
/// leaves it off, sets [ReminderUiState.permissionDenied] and never asks
/// again by itself. A change schedules or cancels the local reminder first,
/// then saves it; a save that fails keeps the schedule. On the web (Story
/// 12.3) turning it on also registers this browser for Web Push and saves
/// its token and time zone with the settings, and turning it off drops the
/// token from the browser and from the document.

abstract class _$ReminderController extends $Notifier<ReminderUiState> {
  ReminderUiState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReminderUiState, ReminderUiState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReminderUiState, ReminderUiState>,
              ReminderUiState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
