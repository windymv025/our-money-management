import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/auth/account_deletion.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'account_deletion_controller.g.dart';

/// The [DeleteAccount] use case on the app's account repository (Story
/// 5.4).
@Riverpod(keepAlive: true)
DeleteAccount deleteAccount(Ref ref) =>
    DeleteAccount(ref.watch(accountRepositoryProvider));

/// Every member of household [householdId], whatever their status, then
/// every change: for the plan of S37, which covers every household of the
/// user, not only the one shown.
@riverpod
Stream<List<HouseholdMember>> membersOfHousehold(Ref ref, String householdId) =>
    ref.watch(membersRepositoryProvider).watchMembers(householdId);

/// What step 1 of S37 shows: the [plan] of the deletion and the [names] of
/// the households it names, by ID (a household whose name could not be read
/// is missing).
@immutable
final class AccountDeletionPreview {
  /// Creates the preview.
  const new({required this.plan, required this.names});

  /// What deleting the account does to each household.
  final AccountDeletionPlan plan;

  /// The names of the households, user data (never logged, AD-15).
  final Map<String, String> names;

  @override
  bool operator ==(Object other) =>
      other is AccountDeletionPreview &&
      other.plan == plan &&
      other.names.length == names.length &&
      names.entries.every((entry) => other.names[entry.key] == entry.value);

  @override
  int get hashCode => Object.hash(
    plan,
    Object.hashAllUnordered(
      names.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  );

  // The names are user data: kept out of logs.
  @override
  String toString() => 'AccountDeletionPreview($plan)';
}

/// The [AccountDeletionPreview] of the signed-in user
/// ([accountDeletionPlanOf] on the memberships and the members of every
/// active household), or `null` while any of them, or the name of any of
/// those households, is still loading. A failed read stays `null`: step 1
/// keeps "Tiếp tục" off.
@riverpod
AccountDeletionPreview? accountDeletionPreview(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  final memberships = ref.watch(householdMembershipsProvider).value;
  if (uid == null || memberships == null) return null;
  final members = <String, List<HouseholdMember>>{};
  final names = <String, String>{};
  for (final membership in memberships) {
    if (!membership.isActive) continue;
    final id = membership.householdId;
    final list = ref.watch(membersOfHouseholdProvider(id));
    final household = ref.watch(householdByIdProvider(id));
    if (!list.hasValue || (!household.hasValue && !household.hasError)) {
      return null;
    }
    members[id] = list.requireValue;
    final name = household.hasError ? null : household.value?.name;
    if (name != null) names[id] = name;
  }
  final plan = accountDeletionPlanOf(
    uid: uid,
    memberships: memberships,
    membersByHousehold: members,
  );
  return plan == null ? null : AccountDeletionPreview(plan: plan, names: names);
}

/// Where the deletion of the account stands on this device.
enum AccountDeletionPhase {
  /// Nothing running.
  idle,

  /// `deleteAccount` is on its way.
  deleting,

  /// The account is deleted: signing out and clearing the device.
  cleaning,
}

/// Deletes the user's account (Story 5.4, FR-31, CR-1, AD-15) from S37,
/// and clears the device afterwards.
///
/// - [deleteAccount] sends [DeleteAccount]. On success it clears the device
///   without waiting for the sync ([SignOutController.signOutWithoutSync]:
///   the push token, sign-out, the outbox, the drafts and the Firestore
///   cache, a reload on web), then answers `Ok`; S37 closes and calls
///   [SignOutController.finish], which lets the router go to S1. On a
///   failure while the account already carries the tombstone
///   ([accountDeletedProvider]: the server committed, the job stopped or
///   the answer was lost) it calls the Command up to [retries] more times
///   to finish the job, then clears the device all the same and answers
///   `Ok`. Any other failure is back to [AccountDeletionPhase.idle] and
///   returned for S34 to report.
/// - When the account of the signed-in user carries the tombstone while
///   nothing runs (the app opens after a deletion that stopped, or another
///   device deleted the account), it sends `deleteAccount` once to continue
///   the job, then clears the device and goes to S1 whatever the answer.
///
/// While it is not [AccountDeletionPhase.idle], or the tombstone is there,
/// `HouseholdExitController` shows no notice about the households the
/// deletion ends.
@Riverpod(keepAlive: true)
class AccountDeletionController extends _$AccountDeletionController {
  /// How many more times [deleteAccount] calls the Command once the
  /// account carries its tombstone.
  static const int retries = 2;

  @override
  AccountDeletionPhase build() {
    ref.listen(accountDeletedProvider, (_, next) {
      // Only a value from the repository: a rebuild keeps the old one while
      // it loads.
      if (next is AsyncData<bool> && next.value) unawaited(_resume());
    }, fireImmediately: true);
    return AccountDeletionPhase.idle;
  }

  /// Deletes the account, with [newOwners] (household ID to the uid of its
  /// new owner) as described above: `null` while a deletion runs (nothing
  /// is sent), `Ok` once the device is cleared, or the failure.
  Future<Result<void, Failure>?> deleteAccount(
    Map<String, String> newOwners,
  ) async {
    if (state != AccountDeletionPhase.idle) return null;
    state = AccountDeletionPhase.deleting;
    final delete = ref.read(deleteAccountProvider);
    var result = await delete(newOwners);
    if (!ref.mounted) return result;
    if (result is Err && _tombstoneSeen) {
      for (var attempt = 0; attempt < retries && result is Err; attempt++) {
        result = await delete(newOwners);
        if (!ref.mounted) return result;
      }
      await _clean();
      return const Ok(null);
    }
    switch (result) {
      case Ok():
        await _clean();
      case Err():
        state = AccountDeletionPhase.idle;
    }
    return result;
  }

  bool get _tombstoneSeen => ref.read(accountDeletedProvider).value ?? false;

  /// Continues a deletion this device did not start, then clears the
  /// device and lets the router go to S1.
  Future<void> _resume() async {
    if (state != AccountDeletionPhase.idle) return;
    state = AccountDeletionPhase.deleting;
    try {
      await ref.read(deleteAccountProvider)(const {});
    } on Object {
      // Never throws by contract; the device is cleared all the same.
    }
    if (!ref.mounted) return;
    await _clean();
    if (!ref.mounted) return;
    ref.read(signOutControllerProvider.notifier).finish();
  }

  Future<void> _clean() async {
    state = AccountDeletionPhase.cleaning;
    await ref.read(signOutControllerProvider.notifier).signOutWithoutSync();
    if (!ref.mounted) return;
    state = AccountDeletionPhase.idle;
  }
}
