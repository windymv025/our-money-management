import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_error_banner.dart';
import 'package:our_money/presentation/auth/password_field.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// How recent the last sign-in must be for the last step of a deletion
/// ("Xoá Hộ", Story 5.3; "Xoá tài khoản", Story 5.4) to delete at once;
/// older, it asks to sign in again first. Shorter than the server's 5
/// minutes (AD-5), leaving time to read the dialog and room for a clock
/// that is a little off: the server still decides, and its refusal brings
/// the dialog back to signing in again.
const Duration recentSignInLimit = Duration(minutes: 4);

/// The last step of a deletion that needs a recent sign-in (AD-5): the
/// [title], the [body] that this is the last step, and the confirm button
/// [confirmLabel], which runs [send].
///
/// On opening it reads `AuthService.lastSignInAt`: unknown, or older than
/// [recentSignInLimit] by `appClockProvider`, it asks to sign in again
/// ([reauthBody], a password field for an email account) and its button is
/// "Đăng nhập lại và xoá", which signs in again first (a Google popup is
/// opened before anything is awaited, so the browser still counts the
/// tap).
///
/// The button stays off with a progress ring while [send] runs, or while
/// [busy] (the action runs elsewhere). A failed sign-in shows its message
/// in the dialog (a closed popup says nothing); a
/// [RecentSignInRequiredFailure] from [send] brings back signing in again;
/// `null` (nothing was sent) turns the button on again. Any other answer
/// pops the dialog with it. While the call runs, neither the barrier nor
/// "back" closes the dialog.
///
/// The keys start with [keyPrefix]: `{prefix}-step-2`, `{prefix}-password`,
/// `{prefix}-error` and `{prefix}-confirm`.
class RecentSignInConfirmDialog extends ConsumerStatefulWidget {
  /// Creates the dialog.
  const new({
    super.key,
    required this.keyPrefix,
    required this.title,
    required this.body,
    required this.reauthBody,
    required this.confirmLabel,
    required this.send,
    this.busy = false,
  });

  /// The start of every key of the dialog, such as `delete-household`.
  final String keyPrefix;

  /// The question of the last step.
  final String title;

  /// That this is the last step, and what goes.
  final String body;

  /// Why the user must sign in again, added to [body] when they must.
  final String reauthBody;

  /// The confirm button while no sign-in is needed.
  final String confirmLabel;

  /// Sends the deletion: its answer, or `null` when nothing was sent.
  final Future<Result<void, Failure>?> Function() send;

  /// Whether the deletion runs already (its controller is busy).
  final bool busy;

  @override
  ConsumerState<RecentSignInConfirmDialog> createState() =>
      _RecentSignInConfirmDialogState();
}

class _RecentSignInConfirmDialogState
    extends ConsumerState<RecentSignInConfirmDialog> {
  final TextEditingController _password = TextEditingController();

  /// `null` while the last sign-in is being read.
  bool? _signInAgain;
  SignInMethod? _method;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _method = ref.read(authServiceProvider).signInMethod();
    unawaited(_readLastSignIn());
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _readLastSignIn() async {
    final last = await ref.read(authServiceProvider).lastSignInAt();
    if (!mounted) return;
    final now = ref.read(appClockProvider)();
    setState(() {
      _signInAgain = last == null || now.difference(last) > recentSignInLimit;
    });
  }

  bool get _asksPassword => _method == SignInMethod.email;

  Future<void> _confirm() async {
    final l10n = AppLocalizations.of(context);
    if (_signInAgain ?? true) {
      if (_asksPassword && _password.text.isEmpty) {
        setState(() => _error = l10n.authPasswordRequired);
        return;
      }
      final auth = ref.read(authServiceProvider);
      // Started before any await: on web the Google popup must open while
      // the browser still counts the tap.
      final signedIn = _asksPassword
          ? auth.reauthenticateWithEmail(_password.text)
          : auth.reauthenticateWithGoogle();
      setState(() {
        _busy = true;
        _error = null;
      });
      final answer = await signedIn;
      if (!mounted) return;
      if (answer case Err(:final error)) {
        setState(() {
          _busy = false;
          _error = error == AuthError.wrongCredentials && _asksPassword
              ? l10n.deleteHouseholdWrongPassword
              : authErrorMessage(l10n, error);
        });
        return;
      }
      _password.clear();
      _signInAgain = false;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.send();
    if (!mounted) return;
    switch (result) {
      case null:
        // Another one is on its way: nothing was sent.
        setState(() => _busy = false);
      case Err(error: RecentSignInRequiredFailure()):
        setState(() {
          _busy = false;
          _signInAgain = true;
          _error = null;
        });
      case final Result<void, Failure> answer:
        Navigator.of(context).pop(answer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final prefix = widget.keyPrefix;
    final busy = _busy || widget.busy;
    final checking = _signInAgain == null;
    final signInAgain = _signInAgain ?? false;
    final error = _error;
    final label = signInAgain
        ? l10n.deleteHouseholdReauthAction
        : widget.confirmLabel;
    // While the call runs, neither the barrier nor "back" closes the
    // dialog: its answer is what the screen below reports.
    return PopScope(
      canPop: !busy,
      child: ConfirmDialog(
        key: ValueKey('$prefix-step-2'),
        title: widget.title,
        body: [widget.body, if (signInAgain) widget.reauthBody].join('\n\n'),
        status: signInAgain && _asksPassword || error != null || busy
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (signInAgain && _asksPassword)
                    PasswordField(
                      key: ValueKey('$prefix-password'),
                      controller: _password,
                      enabled: !busy,
                      onSubmitted: busy ? null : (_) => unawaited(_confirm()),
                    ),
                  if (error != null) ...[
                    const SizedBox(height: AppSpacing.spaceSm),
                    Semantics(
                      liveRegion: true,
                      child: FieldError(
                        key: ValueKey('$prefix-error'),
                        message: error,
                      ),
                    ),
                  ],
                  if (busy) ...[
                    const SizedBox(height: AppSpacing.spaceSm),
                    const Center(child: CircularProgressIndicator()),
                  ],
                ],
              )
            : null,
        actions: [
          TextButton(
            autofocus: true,
            onPressed: busy ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: ValueKey('$prefix-confirm'),
            style: TextButton.styleFrom(foregroundColor: colors.error),
            onPressed: busy || checking ? null : () => unawaited(_confirm()),
            child: Text(label),
          ),
        ],
      ),
    );
  }
}
