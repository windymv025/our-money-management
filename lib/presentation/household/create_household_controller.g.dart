// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'create_household_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Runs S3: makes the household ID once when the screen opens, keeps the
/// choices, and creates the household through the `HouseholdRepository`.
///
/// A successful creation makes the new household the household of the
/// session ([PreferredHouseholdId.set]); S3 then goes Home once the app
/// shows it. Unexpected failures are reported by the repository adapter,
/// with their error code, not here.

@ProviderFor(CreateHouseholdController)
final createHouseholdControllerProvider = CreateHouseholdControllerProvider._();

/// Runs S3: makes the household ID once when the screen opens, keeps the
/// choices, and creates the household through the `HouseholdRepository`.
///
/// A successful creation makes the new household the household of the
/// session ([PreferredHouseholdId.set]); S3 then goes Home once the app
/// shows it. Unexpected failures are reported by the repository adapter,
/// with their error code, not here.
final class CreateHouseholdControllerProvider
    extends
        $NotifierProvider<CreateHouseholdController, CreateHouseholdFormState> {
  /// Runs S3: makes the household ID once when the screen opens, keeps the
  /// choices, and creates the household through the `HouseholdRepository`.
  ///
  /// A successful creation makes the new household the household of the
  /// session ([PreferredHouseholdId.set]); S3 then goes Home once the app
  /// shows it. Unexpected failures are reported by the repository adapter,
  /// with their error code, not here.
  CreateHouseholdControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'createHouseholdControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$createHouseholdControllerHash();

  @$internal
  @override
  CreateHouseholdController create() => CreateHouseholdController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CreateHouseholdFormState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CreateHouseholdFormState>(value),
    );
  }
}

String _$createHouseholdControllerHash() =>
    r'bf099daccb510b85848da999a7666d186d45c299';

/// Runs S3: makes the household ID once when the screen opens, keeps the
/// choices, and creates the household through the `HouseholdRepository`.
///
/// A successful creation makes the new household the household of the
/// session ([PreferredHouseholdId.set]); S3 then goes Home once the app
/// shows it. Unexpected failures are reported by the repository adapter,
/// with their error code, not here.

abstract class _$CreateHouseholdController
    extends $Notifier<CreateHouseholdFormState> {
  CreateHouseholdFormState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<CreateHouseholdFormState, CreateHouseholdFormState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CreateHouseholdFormState, CreateHouseholdFormState>,
              CreateHouseholdFormState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
