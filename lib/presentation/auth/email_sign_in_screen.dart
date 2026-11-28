import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_error_banner.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/auth/password_field.dart';
import 'package:our_money/presentation/auth/sign_in_controller.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Whether [email] looks like an email: something with an `@`. The server
/// checks the rest.
bool looksLikeEmail(String email) => email.trim().contains('@');

/// Signs in with email and password, with "Quên mật khẩu?" to the reset
/// screen. A failure never says which part was wrong; the email stays and
/// the password is cleared. Editing a field clears the error.
class EmailSignInScreen extends ConsumerStatefulWidget {
  /// Creates the screen, with [initialEmail] filled in.
  const new({super.key, this.initialEmail});

  /// The email to fill in, for example from the create-account screen.
  final String? initialEmail;

  @override
  ConsumerState<EmailSignInScreen> createState() => _EmailSignInScreenState();
}

class _EmailSignInScreenState extends ConsumerState<EmailSignInScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail,
  );
  final TextEditingController _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  SignInController get _controller =>
      ref.read(signInControllerProvider.notifier);

  Future<void> _submit() async {
    if (ref.read(signInControllerProvider).busy) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    _afterAttempt(
      await _controller.signInWithEmail(
        email: _email.text.trim(),
        password: _password.text,
      ),
    );
  }

  Future<void> _retry() async => _afterAttempt(await _controller.retry());

  /// A change to a field clears the error shown for the last attempt.
  void _onChanged(String _) {
    if (ref.read(signInControllerProvider).errorOf(SignInAction.email) !=
        null) {
      _controller.clearError();
    }
  }

  /// Clears the password after a wrong one; the email stays.
  void _afterAttempt(bool ok) {
    if (!mounted || ok) return;
    final error = ref
        .read(signInControllerProvider)
        .errorOf(SignInAction.email);
    if (error == AuthError.wrongCredentials) _password.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(signInControllerProvider);
    final busy = state.busy;
    final error = state.errorOf(SignInAction.email);
    return AuthPage(
      title: l10n.authSignInWithEmail,
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                EmailField(
                  controller: _email,
                  enabled: !busy,
                  validator: (value) => looksLikeEmail(value ?? '')
                      ? null
                      : l10n.authEmailInvalid,
                  onChanged: _onChanged,
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                PasswordField(
                  controller: _password,
                  enabled: !busy,
                  validator: (value) =>
                      (value ?? '').isEmpty ? l10n.authPasswordRequired : null,
                  onChanged: _onChanged,
                  onSubmitted: (_) => unawaited(_submit()),
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: busy
                ? null
                : () {
                    _controller.clearError();
                    context.go(
                      AppRoutes.signInReset,
                      extra: _email.text.trim(),
                    );
                  },
            child: Text(l10n.authForgotPasswordLink),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          AuthErrorBanner(error: error, onRetry: () => unawaited(_retry())),
        ],
        const SizedBox(height: AppSpacing.spaceMd),
        FilledButton(
          onPressed: busy ? null : () => unawaited(_submit()),
          child: ButtonLabel(
            l10n.authSignIn,
            busy: state.running == SignInAction.email,
          ),
        ),
      ],
    );
  }
}
