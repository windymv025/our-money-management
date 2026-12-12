// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'join_household_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Runs S4: checks the code the user typed or the invite link gave, then
/// joins the household through the `HouseholdRepository` (`redeemInvite`).
///
/// - A code that cannot be one ([normalizeInviteCode]) fails with
///   [NotFoundFailure] at once, without a call.
/// - An invite that expired, was used or revoked, a wrong code and too many
///   attempts go back to the code field with the failure.
/// - A missing connection keeps the step and offers [retry].
///
/// Opening the household after joining is the screen's: this controller
/// does not navigate. Unexpected failures are reported by the repository
/// adapter, with their error code only.

@ProviderFor(JoinHouseholdController)
final joinHouseholdControllerProvider = JoinHouseholdControllerProvider._();

/// Runs S4: checks the code the user typed or the invite link gave, then
/// joins the household through the `HouseholdRepository` (`redeemInvite`).
///
/// - A code that cannot be one ([normalizeInviteCode]) fails with
///   [NotFoundFailure] at once, without a call.
/// - An invite that expired, was used or revoked, a wrong code and too many
///   attempts go back to the code field with the failure.
/// - A missing connection keeps the step and offers [retry].
///
/// Opening the household after joining is the screen's: this controller
/// does not navigate. Unexpected failures are reported by the repository
/// adapter, with their error code only.
final class JoinHouseholdControllerProvider
    extends $NotifierProvider<JoinHouseholdController, JoinHouseholdState> {
  /// Runs S4: checks the code the user typed or the invite link gave, then
  /// joins the household through the `HouseholdRepository` (`redeemInvite`).
  ///
  /// - A code that cannot be one ([normalizeInviteCode]) fails with
  ///   [NotFoundFailure] at once, without a call.
  /// - An invite that expired, was used or revoked, a wrong code and too many
  ///   attempts go back to the code field with the failure.
  /// - A missing connection keeps the step and offers [retry].
  ///
  /// Opening the household after joining is the screen's: this controller
  /// does not navigate. Unexpected failures are reported by the repository
  /// adapter, with their error code only.
  JoinHouseholdControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'joinHouseholdControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$joinHouseholdControllerHash();

  @$internal
  @override
  JoinHouseholdController create() => JoinHouseholdController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(JoinHouseholdState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<JoinHouseholdState>(value),
    );
  }
}

String _$joinHouseholdControllerHash() =>
    r'edd427cee1be5bef4be59412748505ed534540e0';

/// Runs S4: checks the code the user typed or the invite link gave, then
/// joins the household through the `HouseholdRepository` (`redeemInvite`).
///
/// - A code that cannot be one ([normalizeInviteCode]) fails with
///   [NotFoundFailure] at once, without a call.
/// - An invite that expired, was used or revoked, a wrong code and too many
///   attempts go back to the code field with the failure.
/// - A missing connection keeps the step and offers [retry].
///
/// Opening the household after joining is the screen's: this controller
/// does not navigate. Unexpected failures are reported by the repository
/// adapter, with their error code only.

abstract class _$JoinHouseholdController extends $Notifier<JoinHouseholdState> {
  JoinHouseholdState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<JoinHouseholdState, JoinHouseholdState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<JoinHouseholdState, JoinHouseholdState>,
              JoinHouseholdState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
