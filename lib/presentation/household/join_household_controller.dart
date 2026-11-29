import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/join_household.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'join_household_controller.g.dart';

/// The call S4 made last, so "Thử lại" repeats exactly that step.
enum JoinCall {
  /// Checking the invite (`redeemInvite` with `join: false`).
  check,

  /// Joining the household (`redeemInvite` with `join: true`).
  join,
}

/// What S4 (join with an invite) holds besides the code field: the code
/// checked last, the answer about it, whether a call is running, and the
/// last failure.
@immutable
final class JoinHouseholdState {
  /// Creates a state; by default the code field with nothing checked.
  const new({
    this.code,
    this.answer,
    this.busy = false,
    this.failure,
    this.lastCall,
  });

  /// The code checked last, in its stored form; a secret, never logged.
  final String? code;

  /// What the server said about [code]: invited, already a member, or
  /// joined. `null` while the code field shows.
  final JoinAnswer? answer;

  /// Whether a call runs, or the household just joined is being opened.
  final bool busy;

  /// Why the last call failed, if it did.
  final Failure? failure;

  /// The call that failed last, for "Thử lại".
  final JoinCall? lastCall;
}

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
@riverpod
class JoinHouseholdController extends _$JoinHouseholdController {
  @override
  JoinHouseholdState build() => const JoinHouseholdState();

  /// Checks the invite of [input], typed or pasted. Does nothing while a
  /// call runs.
  Future<void> check(String input) async {
    if (state.busy) return;
    final code = normalizeInviteCode(input);
    if (code == null) {
      state = const JoinHouseholdState(failure: NotFoundFailure());
      return;
    }
    await _check(code);
  }

  Future<void> _check(String code) async {
    state = JoinHouseholdState(code: code, busy: true);
    final result = await ref
        .read(householdRepositoryProvider)
        .checkInvite(code);
    if (!ref.mounted) return;
    state = switch (result) {
      Ok(value: final answer) => JoinHouseholdState(code: code, answer: answer),
      Err(:final error) => JoinHouseholdState(
        code: code,
        failure: error,
        lastCall: JoinCall.check,
      ),
    };
  }

  /// Joins the household of the invite checked last. Returns the answer
  /// ([JoinStatus.joined] or [JoinStatus.alreadyMember]), or `null` when
  /// it failed or there is no invite to join. After [JoinStatus.joined] the
  /// state stays busy: the screen opens the household.
  Future<JoinAnswer?> join() async {
    final code = state.code;
    final answer = state.answer;
    if (state.busy ||
        code == null ||
        answer == null ||
        answer.status != JoinStatus.invited) {
      return null;
    }
    state = JoinHouseholdState(code: code, answer: answer, busy: true);
    final result = await ref
        .read(householdRepositoryProvider)
        .redeemInvite(code);
    if (!ref.mounted) {
      return switch (result) {
        Ok(:final value) => value,
        Err() => null,
      };
    }
    switch (result) {
      case Ok(value: final joined):
        state = JoinHouseholdState(
          code: code,
          answer: joined,
          busy: joined.status == JoinStatus.joined,
        );
        return joined;
      case Err(:final error):
        // Offline or an unexpected error: the invite still shows, with the
        // error. An invite that cannot be used goes back to the code field.
        final keep =
            error is NetworkRequiredFailure || error is SyncRejectedFailure;
        state = JoinHouseholdState(
          code: code,
          answer: keep ? answer : null,
          failure: error,
          lastCall: JoinCall.join,
        );
        return null;
    }
  }

  /// Repeats the call that failed last ("Thử lại"). Returns what [join]
  /// returns when that was joining, otherwise `null`.
  Future<JoinAnswer?> retry() async {
    final code = state.code;
    if (state.busy || code == null) return null;
    switch (state.lastCall) {
      case JoinCall.check:
        await _check(code);
        return null;
      case JoinCall.join:
        return await join();
      case null:
        return null;
    }
  }

  /// Marks the household as being opened ("Mở Hộ"): the buttons turn off.
  void opening() {
    if (state.busy) return;
    state = JoinHouseholdState(
      code: state.code,
      answer: state.answer,
      busy: true,
    );
  }

  /// Back to an empty code field ("Dùng mã khác").
  void useAnotherCode() {
    if (state.busy) return;
    state = const JoinHouseholdState();
  }
}
