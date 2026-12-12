// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_lock_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The random source of the PIN salt: secure by default; tests override it.

@ProviderFor(appLockRandom)
final appLockRandomProvider = AppLockRandomProvider._();

/// The random source of the PIN salt: secure by default; tests override it.

final class AppLockRandomProvider
    extends $FunctionalProvider<Random, Random, Random>
    with $Provider<Random> {
  /// The random source of the PIN salt: secure by default; tests override it.
  AppLockRandomProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appLockRandomProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appLockRandomHash();

  @$internal
  @override
  $ProviderElement<Random> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Random create(Ref ref) {
    return appLockRandom(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Random value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Random>(value),
    );
  }
}

String _$appLockRandomHash() => r'0b814947260dee882e8dfbba2de167cd853cf350';

/// Whether this device can unlock with biometrics (settings offer the
/// choice only then).

@ProviderFor(biometricAvailable)
final biometricAvailableProvider = BiometricAvailableProvider._();

/// Whether this device can unlock with biometrics (settings offer the
/// choice only then).

final class BiometricAvailableProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  /// Whether this device can unlock with biometrics (settings offer the
  /// choice only then).
  BiometricAvailableProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'biometricAvailableProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$biometricAvailableHash();

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    return biometricAvailable(ref);
  }
}

String _$biometricAvailableHash() =>
    r'82cf6022d24cc0a76ce55b354be2f6f3a01cb1d3';

/// The app lock: a cover screen over the app (S6), not encryption (AD-15).
///
/// The lock is read from the device before the first frame
/// ([initialAppLockProvider]); an app that starts with a lock starts
/// locked. Leaving the app notes the time; coming back locks again when the
/// user's timeout has passed ([shouldLockAfterAway]). The controller keeps
/// no PIN, only its salted hash (through the repository).
///
/// While the lock is on, the Android window is protected from the recent
/// apps screen and screenshots.

@ProviderFor(AppLockController)
final appLockControllerProvider = AppLockControllerProvider._();

/// The app lock: a cover screen over the app (S6), not encryption (AD-15).
///
/// The lock is read from the device before the first frame
/// ([initialAppLockProvider]); an app that starts with a lock starts
/// locked. Leaving the app notes the time; coming back locks again when the
/// user's timeout has passed ([shouldLockAfterAway]). The controller keeps
/// no PIN, only its salted hash (through the repository).
///
/// While the lock is on, the Android window is protected from the recent
/// apps screen and screenshots.
final class AppLockControllerProvider
    extends $NotifierProvider<AppLockController, AppLockState> {
  /// The app lock: a cover screen over the app (S6), not encryption (AD-15).
  ///
  /// The lock is read from the device before the first frame
  /// ([initialAppLockProvider]); an app that starts with a lock starts
  /// locked. Leaving the app notes the time; coming back locks again when the
  /// user's timeout has passed ([shouldLockAfterAway]). The controller keeps
  /// no PIN, only its salted hash (through the repository).
  ///
  /// While the lock is on, the Android window is protected from the recent
  /// apps screen and screenshots.
  AppLockControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appLockControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appLockControllerHash();

  @$internal
  @override
  AppLockController create() => AppLockController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppLockState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppLockState>(value),
    );
  }
}

String _$appLockControllerHash() => r'e7d83da7a4cbe58871d627167610790015b5d6af';

/// The app lock: a cover screen over the app (S6), not encryption (AD-15).
///
/// The lock is read from the device before the first frame
/// ([initialAppLockProvider]); an app that starts with a lock starts
/// locked. Leaving the app notes the time; coming back locks again when the
/// user's timeout has passed ([shouldLockAfterAway]). The controller keeps
/// no PIN, only its salted hash (through the repository).
///
/// While the lock is on, the Android window is protected from the recent
/// apps screen and screenshots.

abstract class _$AppLockController extends $Notifier<AppLockState> {
  AppLockState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AppLockState, AppLockState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AppLockState, AppLockState>,
              AppLockState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
