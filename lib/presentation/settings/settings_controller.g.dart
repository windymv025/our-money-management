// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Saves the choices made on the settings screen (S34) to the signed-in
/// user's settings. Its state is the failure of the last save, if any.
///
/// The app changes at once: the repository's local snapshot reaches
/// [currentUserSettingsProvider] before the server answers. Each method
/// returns the [Failure] when the server refused the change, so the screen
/// can tell the user; offline it waits for the sync and returns nothing
/// until then. A refused save is reported by the repository adapter, with
/// its error code only, not here.

@ProviderFor(SettingsController)
final settingsControllerProvider = SettingsControllerProvider._();

/// Saves the choices made on the settings screen (S34) to the signed-in
/// user's settings. Its state is the failure of the last save, if any.
///
/// The app changes at once: the repository's local snapshot reaches
/// [currentUserSettingsProvider] before the server answers. Each method
/// returns the [Failure] when the server refused the change, so the screen
/// can tell the user; offline it waits for the sync and returns nothing
/// until then. A refused save is reported by the repository adapter, with
/// its error code only, not here.
final class SettingsControllerProvider
    extends $NotifierProvider<SettingsController, Failure?> {
  /// Saves the choices made on the settings screen (S34) to the signed-in
  /// user's settings. Its state is the failure of the last save, if any.
  ///
  /// The app changes at once: the repository's local snapshot reaches
  /// [currentUserSettingsProvider] before the server answers. Each method
  /// returns the [Failure] when the server refused the change, so the screen
  /// can tell the user; offline it waits for the sync and returns nothing
  /// until then. A refused save is reported by the repository adapter, with
  /// its error code only, not here.
  SettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'settingsControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$settingsControllerHash();

  @$internal
  @override
  SettingsController create() => SettingsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Failure? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Failure?>(value),
    );
  }
}

String _$settingsControllerHash() =>
    r'7acb548e0ca0dbf531474d9075f271448fa8d724';

/// Saves the choices made on the settings screen (S34) to the signed-in
/// user's settings. Its state is the failure of the last save, if any.
///
/// The app changes at once: the repository's local snapshot reaches
/// [currentUserSettingsProvider] before the server answers. Each method
/// returns the [Failure] when the server refused the change, so the screen
/// can tell the user; offline it waits for the sync and returns nothing
/// until then. A refused save is reported by the repository adapter, with
/// its error code only, not here.

abstract class _$SettingsController extends $Notifier<Failure?> {
  Failure? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Failure?, Failure?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Failure?, Failure?>,
              Failure?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
