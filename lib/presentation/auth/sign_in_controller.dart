import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/services/auth_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sign_in_controller.g.dart';

/// The actions of the sign-in screens.
enum SignInAction {
  /// "Tiếp tục với Google" on S1.
  google,

  /// Sign in on the email sign-in screen.
  email,

  /// Create an account on the create-account screen.
  create,

  /// Send a reset link on the password reset screen.
  reset,
}

/// What the sign-in screens show: the action running, the last failure,
/// the shared-computer choice, and whether the last successful sign-in
/// created the account.
@immutable
final class SignInState {
  /// Creates a state.
  const new({
    this.running,
    this.failedAction,
    this.error,
    this.sharedDevice = false,
    this.createdAccount = false,
  });

  /// The action waiting for an answer, if any. While set, every button of
  /// the sign-in screens is off.
  final SignInAction? running;

  /// The action that failed with [error].
  final SignInAction? failedAction;

  /// Why [failedAction] failed. Never [AuthError.cancelled].
  final AuthError? error;

  /// Whether "Máy dùng chung" is ticked (web only).
  final bool sharedDevice;

  /// Whether the last successful sign-in created a new account
  /// ([AuthUser.isNewAccount]), such as a Google account new to the app. The
  /// public deletion page (S8) reads it after "Tiếp tục với Google".
  final bool createdAccount;

  /// Whether an action is running.
  bool get busy => running != null;

  /// The error of [action], if it was the last one to fail.
  AuthError? errorOf(SignInAction action) =>
      failedAction == action ? error : null;
}

/// Runs the sign-in actions of S1 and the email screens through the
/// `AuthService` and keeps their [SignInState].
///
/// One action runs at a time. The last failed action can run again with the
/// same input through [retry] ("Thử lại"). A successful sign-in needs no
/// navigation here: the router follows the sign-in state. Unexpected
/// failures are reported by the `AuthService` adapter, with their error code,
/// not here.
@riverpod
class SignInController extends _$SignInController {
  Future<bool> Function()? _retry;

  @override
  SignInState build() => const SignInState();

  /// Ticks or unticks "Máy dùng chung".
  void setSharedDevice({required bool value}) {
    state = SignInState(
      running: state.running,
      failedAction: state.failedAction,
      error: state.error,
      sharedDevice: value,
      createdAccount: state.createdAccount,
    );
  }

  /// Forgets the last failure, for example before opening another sign-in
  /// screen.
  void clearError() {
    _retry = null;
    state = SignInState(
      running: state.running,
      sharedDevice: state.sharedDevice,
      createdAccount: state.createdAccount,
    );
  }

  /// Signs in with Google. Returns whether it succeeded.
  Future<bool> signInWithGoogle() => _run(
    SignInAction.google,
    () => _service.signInWithGoogle(sharedDevice: state.sharedDevice),
  );

  /// Signs in with [email] and [password]. Returns whether it succeeded.
  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) => _run(
    SignInAction.email,
    () => _service.signInWithEmail(
      email: email,
      password: password,
      sharedDevice: state.sharedDevice,
    ),
  );

  /// Creates an account with [email] and [password]. Returns whether it
  /// succeeded.
  Future<bool> createAccount({
    required String email,
    required String password,
  }) => _run(
    SignInAction.create,
    () => _service.createAccountWithEmail(
      email: email,
      password: password,
      sharedDevice: state.sharedDevice,
    ),
  );

  /// Sends a password reset link to [email]. Returns whether it was sent
  /// (or would have been, for an email without an account).
  Future<bool> sendPasswordReset(String email) =>
      _run(SignInAction.reset, () => _service.sendPasswordReset(email));

  /// Runs the last failed action again with the same input. Returns whether
  /// it succeeded; `false` when there is nothing to retry.
  Future<bool> retry() => _retry?.call() ?? Future.value(false);

  Future<bool> _run(
    SignInAction action,
    Future<Result<Object?, AuthError>> Function() call,
  ) async {
    if (state.busy) return false;
    state = SignInState(
      running: action,
      sharedDevice: state.sharedDevice,
      createdAccount: state.createdAccount,
    );
    final result = await call();
    if (!ref.mounted) return result.isOk;
    switch (result) {
      case Ok(:final value):
        _retry = null;
        state = SignInState(
          sharedDevice: state.sharedDevice,
          // A password reset signs nobody in: the last sign-in still counts.
          createdAccount: switch (value) {
            AuthUser(:final isNewAccount) => isNewAccount,
            _ => state.createdAccount,
          },
        );
        return true;
      case Err(error: AuthError.cancelled):
        // The user closed the popup or browser tab: stay, say nothing.
        _retry = null;
        state = SignInState(
          sharedDevice: state.sharedDevice,
          createdAccount: state.createdAccount,
        );
        return false;
      case Err(:final error):
        _retry = () => _run(action, call);
        state = SignInState(
          failedAction: action,
          error: error,
          sharedDevice: state.sharedDevice,
          createdAccount: state.createdAccount,
        );
        return false;
    }
  }

  AuthService get _service => ref.read(authServiceProvider);
}
