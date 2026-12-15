import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/profile_rules.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';

/// Whether the household already keeps [maxNutritionProfiles] live profiles.
bool profileLimitReached(Iterable<NutritionProfile> profiles) =>
    profiles.where((profile) => profile.deletedAt == null).length >=
    maxNutritionProfiles;

/// Whether a live profile of [membershipId] exists, so a second one cannot be
/// made for the same member (AD-35).
bool memberHasProfile(
  Iterable<NutritionProfile> profiles,
  String membershipId,
) => profiles.any(
  (profile) =>
      profile.deletedAt == null && profile.membershipId == membershipId,
);

/// The use cases of the nutrition profile (Hồ sơ ăn uống, FR-73, AD-35). Every
/// write goes through [NutritionWriter]; a profile is created only after the
/// `nutrition_profile` consent is recorded, which needs the network.
final class NutritionProfileUseCases {
  /// Creates the use cases over [backend] (consent) and [writer], for the
  /// user of [scope].
  const new({
    required this.backend,
    required this.writer,
    required this.scope,
    this.newProfileId = newId,
  });

  /// Where the consent is recorded.
  final NutritionBackend backend;

  /// The gate every write goes through.
  final NutritionWriter writer;

  /// Whose data is open.
  final NutritionScope scope;

  /// Makes the ID of a new profile (a UUID v7).
  final String Function() newProfileId;

  /// Creates [draft] as a new profile of [existing]'s household.
  ///
  /// Checks the ranges ([InvalidDataFailure]), the limit of
  /// [maxNutritionProfiles] live profiles and one profile per member
  /// ([ConflictFailure]). Records the `nutrition_profile` consent first
  /// (`subject_is_self` is whether the profile is linked to the caller's own
  /// membership, [ownMembershipId]); then writes the profile with the
  /// `consent_id`. Nothing is written when the consent fails.
  Future<Result<NutritionProfile, Failure>> create(
    NutritionProfile draft, {
    required Iterable<NutritionProfile> existing,
    required String? ownMembershipId,
    required int policyVersion,
    required String locale,
  }) async {
    if (profileIssues(draft).isNotEmpty) return const Err(InvalidDataFailure());
    if (profileLimitReached(existing)) return const Err(ConflictFailure());
    final membershipId = draft.membershipId;
    if (membershipId != null && memberHasProfile(existing, membershipId)) {
      return const Err(ConflictFailure());
    }
    final id = newProfileId();
    final consent = await backend.recordConsent(
      scope,
      policyVersion: policyVersion,
      locale: locale,
      subjectProfileId: id,
      subjectIsSelf: membershipId != null && membershipId == ownMembershipId,
    );
    final String consentId;
    switch (consent) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        consentId = value;
    }
    final profile = draft.copyWith(
      id: id,
      consentId: consentId,
      deletedAt: null,
    );
    return await _write(ProfileChange.create(profile), profile);
  }

  /// Saves [edited] over the stored profile. Works offline: the write shows
  /// at once and syncs later. The ID, the member and the consent stay those
  /// of [stored].
  Future<Result<NutritionProfile, Failure>> update(
    NutritionProfile stored,
    NutritionProfile edited,
  ) async {
    final next = edited.copyWith(
      id: stored.id,
      membershipId: stored.membershipId,
      consentId: stored.consentId,
      importBatchId: stored.importBatchId,
      deletedAt: stored.deletedAt,
    );
    if (stored.deletedAt != null) return const Err(NotFoundFailure());
    if (profileIssues(next).isNotEmpty) return const Err(InvalidDataFailure());
    return await _write(ProfileChange.update(next), next);
  }

  /// Starts a new stretch of [stored]: the start day and the start weight
  /// become those of [latestWeighIn], the newest weigh-in of the profile.
  Future<Result<NutritionProfile, Failure>> startNewStretch(
    NutritionProfile stored,
    WeightEntry latestWeighIn,
  ) => update(
    stored,
    stored.copyWith(
      planStartOn: latestWeighIn.occurredOn,
      startWeightKg: latestWeighIn.weightKg,
    ),
  );

  /// Soft-deletes [stored]; it can be restored for 30 days.
  Future<Result<NutritionProfile, Failure>> delete(NutritionProfile stored) =>
      _write(ProfileChange.delete(stored), stored);

  /// Deletes [stored] for good, with every plan item and weight of it (the
  /// `purgeNutritionProfile` Command, Story 23.4). Needs a connection. The
  /// server decides who may: the owner, or the member [stored] is linked to.
  Future<Result<void, Failure>> purge(NutritionProfile stored) =>
      backend.purgeProfile(scope, stored.id);

  /// Restores the deleted [stored]; [ConflictFailure] after
  /// [nutritionRestoreWindow], when [existing] already holds the limit of
  /// live profiles, or when the member of [stored] has another live profile.
  Future<Result<NutritionProfile, Failure>> restore(
    NutritionProfile stored, {
    Iterable<NutritionProfile> existing = const [],
  }) {
    if (stored.deletedAt == null) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    final membershipId = stored.membershipId;
    if (profileLimitReached(existing) ||
        (membershipId != null && memberHasProfile(existing, membershipId))) {
      return Future.value(const Err(ConflictFailure()));
    }
    return _write(ProfileChange.restore(stored), stored);
  }

  Future<Result<NutritionProfile, Failure>> _write(
    NutritionChange change,
    NutritionProfile profile,
  ) async {
    final written = await writer.write([change]);
    return switch (written) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(_stamped(value) ?? profile),
    };
  }

  /// The profile as the writer stamped it (`editedAt`, `deletedAt`), or
  /// `null` when the batches do not hold it.
  NutritionProfile? _stamped(List<NutritionBatch> batches) {
    for (final batch in batches) {
      for (final change in batch.changes) {
        if (change is ProfileChange) return change.profile;
      }
    }
    return null;
  }
}

/// The weigh-in of [profileId] on the latest day among [weights] (live
/// entries), or `null` when there is none. A later write of the same day wins
/// by `editedAt`.
WeightEntry? latestWeighIn(Iterable<WeightEntry> weights, String profileId) {
  WeightEntry? latest;
  for (final entry in weights) {
    if (entry.profileId != profileId || entry.deletedAt != null) continue;
    if (latest == null) {
      latest = entry;
      continue;
    }
    final byDay = entry.occurredOn.compareTo(latest.occurredOn);
    if (byDay > 0 || (byDay == 0 && entry.editedAt.isAfter(latest.editedAt))) {
      latest = entry;
    }
  }
  return latest;
}
