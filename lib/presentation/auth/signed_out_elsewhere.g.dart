// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'signed_out_elsewhere.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// On web, reloads the page when the user was signed out by something else
/// than this tab's own sign-out, such as sign-out in another tab of the app
/// (AD-15, Story 2.8).
///
/// The Firestore web cache is shared by every tab, and the tab that signs
/// out can only clear it once no other tab holds it. So this tab lets go:
/// after the reload it shows S1, which does not use Firestore, and the next
/// start clears what is left (`LocalDataRepository.clearLeftovers`).
///
/// It reloads ([pageReloaderProvider]) only when all of these hold:
///
/// - the app runs on web ([isWebProvider]);
/// - [authStateProvider] goes from a user to `null`;
/// - [signOutControllerProvider] is neither [SignOutPhase.signingOut] nor
///   [SignOutPhase.waitingForSync] (this tab is not signing out itself; a
///   sign-out of its own that failed does not hold the reload back);
/// - [householdExitControllerProvider] is not
///   [HouseholdExitPhase.cleaning] (this tab is not clearing the device).
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(signedOutElsewhere)
final signedOutElsewhereProvider = SignedOutElsewhereProvider._();

/// On web, reloads the page when the user was signed out by something else
/// than this tab's own sign-out, such as sign-out in another tab of the app
/// (AD-15, Story 2.8).
///
/// The Firestore web cache is shared by every tab, and the tab that signs
/// out can only clear it once no other tab holds it. So this tab lets go:
/// after the reload it shows S1, which does not use Firestore, and the next
/// start clears what is left (`LocalDataRepository.clearLeftovers`).
///
/// It reloads ([pageReloaderProvider]) only when all of these hold:
///
/// - the app runs on web ([isWebProvider]);
/// - [authStateProvider] goes from a user to `null`;
/// - [signOutControllerProvider] is neither [SignOutPhase.signingOut] nor
///   [SignOutPhase.waitingForSync] (this tab is not signing out itself; a
///   sign-out of its own that failed does not hold the reload back);
/// - [householdExitControllerProvider] is not
///   [HouseholdExitPhase.cleaning] (this tab is not clearing the device).
///
/// Watched by the root widget, so it lives as long as the app.

final class SignedOutElsewhereProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// On web, reloads the page when the user was signed out by something else
  /// than this tab's own sign-out, such as sign-out in another tab of the app
  /// (AD-15, Story 2.8).
  ///
  /// The Firestore web cache is shared by every tab, and the tab that signs
  /// out can only clear it once no other tab holds it. So this tab lets go:
  /// after the reload it shows S1, which does not use Firestore, and the next
  /// start clears what is left (`LocalDataRepository.clearLeftovers`).
  ///
  /// It reloads ([pageReloaderProvider]) only when all of these hold:
  ///
  /// - the app runs on web ([isWebProvider]);
  /// - [authStateProvider] goes from a user to `null`;
  /// - [signOutControllerProvider] is neither [SignOutPhase.signingOut] nor
  ///   [SignOutPhase.waitingForSync] (this tab is not signing out itself; a
  ///   sign-out of its own that failed does not hold the reload back);
  /// - [householdExitControllerProvider] is not
  ///   [HouseholdExitPhase.cleaning] (this tab is not clearing the device).
  ///
  /// Watched by the root widget, so it lives as long as the app.
  SignedOutElsewhereProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'signedOutElsewhereProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$signedOutElsewhereHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return signedOutElsewhere(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$signedOutElsewhereHash() =>
    r'f1563a85b8aee86844869f5235b8086d631ee283';
