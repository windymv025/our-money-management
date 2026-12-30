import 'package:cloud_functions/cloud_functions.dart'
    show FirebaseFunctions, HttpsCallableOptions;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_purger.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;

/// The name of the Command that deletes a money account for good.
const String purgeAccountCommand = 'purgeAccount';

/// The request data of `purgeAccount`: exactly the household, the account
/// and whether it is a private fund of the caller.
Map<String, Object> purgeAccountPayload({
  required String householdId,
  required Account account,
}) => {
  'household_id': householdId,
  'account_id': account.id,
  'private': account.visibility is PrivateVisibility,
};

/// [AccountPurger] on the `purgeAccount` Command (AD-5): it needs the
/// network, and offline it fails at once.
final class FunctionsAccountPurger implements AccountPurger {
  /// Creates the purger of household [householdId].
  const new({required this.householdId, this.connectivity});

  /// The household of the accounts.
  final String householdId;

  /// Tells whether the device is online, when given.
  final ConnectivityService? connectivity;

  @override
  Future<Result<void, Failure>> purge(Account account) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    try {
      await FirebaseFunctions.instanceFor(region: functionsRegion)
          .httpsCallable(
            purgeAccountCommand,
            // As long as the Command itself may run.
            options: HttpsCallableOptions(
              timeout: const Duration(seconds: 300),
            ),
          )
          .call<Object?>(
            purgeAccountPayload(householdId: householdId, account: account),
          );
      return const Ok(null);
    } on FirebaseException catch (error) {
      if (isCommandNetworkErrorCode(error.code) ||
          isWebOfflineError(
            isWeb: kIsWeb,
            code: error.code,
            message: error.message,
          )) {
        return const Err(NetworkRequiredFailure());
      }
      return Err(switch (error.code) {
        'permission-denied' => const PermissionDeniedFailure(),
        'not-found' => const NotFoundFailure(),
        _ => const SyncRejectedFailure(),
      });
    } on Object {
      return const Err(SyncRejectedFailure());
    }
  }
}
