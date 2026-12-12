// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sign_in_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Runs the sign-in actions of S1 and the email screens through the
/// `AuthService` and keeps their [SignInState].
///
/// One action runs at a time. The last failed action can run again with the
/// same input through [retry] ("Thử lại"). A successful sign-in needs no
/// navigation here: the router follows the sign-in state. Unexpected
/// failures are reported by the `AuthService` adapter, with their error code,
/// not here.

@ProviderFor(SignInController)
final signInControllerProvider = SignInControllerProvider._();

/// Runs the sign-in actions of S1 and the email screens through the
/// `AuthService` and keeps their [SignInState].
///
/// One action runs at a time. The last failed action can run again with the
/// same input through [retry] ("Thử lại"). A successful sign-in needs no
/// navigation here: the router follows the sign-in state. Unexpected
/// failures are reported by the `AuthService` adapter, with their error code,
/// not here.
final class SignInControllerProvider
    extends $NotifierProvider<SignInController, SignInState> {
  /// Runs the sign-in actions of S1 and the email screens through the
  /// `AuthService` and keeps their [SignInState].
  ///
  /// One action runs at a time. The last failed action can run again with the
  /// same input through [retry] ("Thử lại"). A successful sign-in needs no
  /// navigation here: the router follows the sign-in state. Unexpected
  /// failures are reported by the `AuthService` adapter, with their error code,
  /// not here.
  SignInControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'signInControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$signInControllerHash();

  @$internal
  @override
  SignInController create() => SignInController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SignInState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SignInState>(value),
    );
  }
}

String _$signInControllerHash() => r'845fa035a021124fe7f959679a8fe503e84fa6a1';

/// Runs the sign-in actions of S1 and the email screens through the
/// `AuthService` and keeps their [SignInState].
///
/// One action runs at a time. The last failed action can run again with the
/// same input through [retry] ("Thử lại"). A successful sign-in needs no
/// navigation here: the router follows the sign-in state. Unexpected
/// failures are reported by the `AuthService` adapter, with their error code,
/// not here.

abstract class _$SignInController extends $Notifier<SignInState> {
  SignInState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SignInState, SignInState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SignInState, SignInState>,
              SignInState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
