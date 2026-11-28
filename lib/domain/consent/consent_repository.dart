import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

/// Reads the signed-in user's consent and records new consent (CR-1, CR-2,
/// AD-24).
///
/// The Firestore adapter lives in `data/firestore/`. Consent records are
/// written only by the `recordConsent` Command; nothing about consent is kept
/// on the device or in `users/{uid}`.
abstract interface class ConsentRepository {
  /// The consent state of [uid] under the current terms, then every change.
  ///
  /// A failure to read comes as a stream error.
  Stream<ConsentState> watch(String uid);

  /// Records consent to the core purpose and the optional [choices] for the
  /// terms [policyVersion], shown in [locale] (`vi` or `en`).
  ///
  /// Needs a connection. Never throws: fails with [NetworkRequiredFailure]
  /// when offline, [ConsentRequiredFailure] when the terms changed in the
  /// meantime, and [SyncRejectedFailure] otherwise.
  Future<Result<void, Failure>> record({
    required ConsentChoices choices,
    required int policyVersion,
    required String locale,
  });
}
