// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'consent_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Runs the consent screen: the switches start from the user's latest
/// choices (both off the first time), and "Đồng ý và tiếp tục" records the
/// consent through the `ConsentRepository`.
///
/// A successful save needs no navigation here: the router follows the
/// consent state. Unexpected failures are reported by the repository
/// adapter, with their error code, not here.

@ProviderFor(ConsentController)
final consentControllerProvider = ConsentControllerProvider._();

/// Runs the consent screen: the switches start from the user's latest
/// choices (both off the first time), and "Đồng ý và tiếp tục" records the
/// consent through the `ConsentRepository`.
///
/// A successful save needs no navigation here: the router follows the
/// consent state. Unexpected failures are reported by the repository
/// adapter, with their error code, not here.
final class ConsentControllerProvider
    extends $NotifierProvider<ConsentController, ConsentFormState> {
  /// Runs the consent screen: the switches start from the user's latest
  /// choices (both off the first time), and "Đồng ý và tiếp tục" records the
  /// consent through the `ConsentRepository`.
  ///
  /// A successful save needs no navigation here: the router follows the
  /// consent state. Unexpected failures are reported by the repository
  /// adapter, with their error code, not here.
  ConsentControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'consentControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$consentControllerHash();

  @$internal
  @override
  ConsentController create() => ConsentController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConsentFormState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ConsentFormState>(value),
    );
  }
}

String _$consentControllerHash() => r'163c72abeb4dacd4033c3eaa0efcde692ed23008';

/// Runs the consent screen: the switches start from the user's latest
/// choices (both off the first time), and "Đồng ý và tiếp tục" records the
/// consent through the `ConsentRepository`.
///
/// A successful save needs no navigation here: the router follows the
/// consent state. Unexpected failures are reported by the repository
/// adapter, with their error code, not here.

abstract class _$ConsentController extends $Notifier<ConsentFormState> {
  ConsentFormState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ConsentFormState, ConsentFormState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ConsentFormState, ConsentFormState>,
              ConsentFormState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
