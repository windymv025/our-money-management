import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_error_banner.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/auth/password_field.dart';
import 'package:our_money/presentation/auth/sign_in_controller.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Sends a password reset link. Whatever the email, the answer is the same
/// ("Nếu email này có tài khoản, …"), so it never tells whether an email has
/// an account; only being offline or rate limited shows an error.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  /// Creates the screen, with [initialEmail] filled in.
  const new({super.key, this.initialEmail});

  /// The email to fill in.
  final String? initialEmail;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail,
  );
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  SignInController get _controller =>
      ref.read(signInControllerProvider.notifier);

  Future<void> _submit() async {
    if (ref.read(signInControllerProvider).busy) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    _afterAttempt(await _controller.sendPasswordReset(_email.text.trim()));
  }

  Future<void> _retry() async => _afterAttempt(await _controller.retry());

  /// A change to the email clears the error, so "Thử lại" never resends to
  /// the old email.
  void _onChanged(String _) {
    if (ref.read(signInControllerProvider).errorOf(SignInAction.reset) !=
        null) {
      _controller.clearError();
    }
  }

  void _afterAttempt(bool sent) {
    if (mounted && sent) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(signInControllerProvider);
    final busy = state.busy;
    final error = state.errorOf(SignInAction.reset);
    if (_sent) {
      return AuthPage(
        title: l10n.authForgotPasswordTitle,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.authResetLinkSent,
              style: AppTypography.bodyLg.copyWith(
                color: context.appColors.onSurface,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceLg),
          FilledButton(
            onPressed: () {
              _controller.clearError();
              context.go(AppRoutes.signIn);
            },
            child: ButtonLabel(l10n.authBackToSignIn),
          ),
        ],
      );
    }
    return AuthPage(
      title: l10n.authForgotPasswordTitle,
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: EmailField(
              controller: _email,
              enabled: !busy,
              textInputAction: TextInputAction.done,
              // Only an empty email is refused here; any other answer is
              // the same, so nothing tells whether an email has an account.
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? l10n.authEmailInvalid : null,
              onChanged: _onChanged,
              onSubmitted: (_) => unawaited(_submit()),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          AuthErrorBanner(error: error, onRetry: () => unawaited(_retry())),
        ],
        const SizedBox(height: AppSpacing.spaceLg),
        FilledButton(
          onPressed: busy ? null : () => unawaited(_submit()),
          child: ButtonLabel(
            l10n.authSendResetLink,
            busy: state.running == SignInAction.reset,
          ),
        ),
      ],
    );
  }
}
