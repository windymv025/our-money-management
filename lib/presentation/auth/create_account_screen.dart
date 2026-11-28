import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_error_banner.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/auth/email_sign_in_screen.dart';
import 'package:our_money/presentation/auth/password_field.dart';
import 'package:our_money/presentation/auth/sign_in_controller.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Shortest password a new account may have.
const int minPasswordLength = 8;

/// Creates an account with email and password. The length rule shows under
/// the password field before typing and is checked on the device first.
/// For an email that already has an account it offers "Đăng nhập" and
/// "Quên mật khẩu", both with the email filled in.
class CreateAccountScreen extends ConsumerStatefulWidget {
  /// Creates the screen, with [initialEmail] filled in.
  const new({super.key, this.initialEmail});

  /// The email to fill in.
  final String? initialEmail;

  @override
  ConsumerState<CreateAccountScreen> createState() =>
      _CreateAccountScreenState();
}

class _CreateAccountScreenState extends ConsumerState<CreateAccountScreen> {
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
    await _controller.createAccount(
      email: _email.text.trim(),
      password: _password.text,
    );
  }

  /// A change to a field clears an error the server gave for it.
  void _onChanged(String _) {
    if (ref.read(signInControllerProvider).errorOf(SignInAction.create) !=
        null) {
      _controller.clearError();
    }
  }

  void _open(String location) {
    _controller.clearError();
    context.go(location, extra: _email.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(signInControllerProvider);
    final busy = state.busy;
    final error = state.errorOf(SignInAction.create);
    return AuthPage(
      title: l10n.authCreateAccountWithEmail,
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
                  forceErrorText: error == AuthError.invalidEmail
                      ? l10n.authEmailInvalid
                      : null,
                  onChanged: _onChanged,
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                PasswordField(
                  controller: _password,
                  newPassword: true,
                  enabled: !busy,
                  helperText: l10n.authPasswordHelper,
                  validator: (value) => (value ?? '').length < minPasswordLength
                      ? l10n.authPasswordTooShort
                      : null,
                  forceErrorText: error == AuthError.weakPassword
                      ? l10n.authPasswordTooShort
                      : null,
                  onChanged: _onChanged,
                  onSubmitted: (_) => unawaited(_submit()),
                ),
              ],
            ),
          ),
        ),
        if (error != null &&
            error != AuthError.invalidEmail &&
            error != AuthError.weakPassword) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          AuthErrorBanner(
            error: error,
            onRetry: () => unawaited(_controller.retry()),
            onSignIn: () => _open(AppRoutes.signInEmail),
            onResetPassword: () => _open(AppRoutes.signInReset),
          ),
        ],
        const SizedBox(height: AppSpacing.spaceLg),
        FilledButton(
          onPressed: busy ? null : () => unawaited(_submit()),
          child: ButtonLabel(
            l10n.authCreateAccount,
            busy: state.running == SignInAction.create,
          ),
        ),
      ],
    );
  }
}
