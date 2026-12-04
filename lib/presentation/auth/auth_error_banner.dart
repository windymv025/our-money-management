import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The message for [error] in the language of [l10n], or `null` for
/// [AuthError.cancelled], which is not shown.
String? authErrorMessage(AppLocalizations l10n, AuthError error) =>
    switch (error) {
      AuthError.wrongCredentials => l10n.authWrongCredentials,
      AuthError.tooManyRequests => l10n.authTooManyRequests,
      AuthError.emailAlreadyInUse => l10n.authEmailAlreadyInUse,
      AuthError.invalidEmail => l10n.authEmailInvalid,
      AuthError.weakPassword => l10n.authPasswordTooShort,
      AuthError.networkRequired => l10n.authNetworkRequired,
      AuthError.wrongAccount => l10n.authWrongAccount,
      AuthError.unknown => l10n.authUnknownError,
      AuthError.cancelled => null,
    };

/// A sign-in failure under a form, as a DESIGN `field-error`, with the
/// buttons that help: "Thử lại" when offline ([onRetry]), "Đăng nhập" and
/// "Quên mật khẩu" when the email already has an account ([onSignIn],
/// [onResetPassword]).
///
/// Announced to screen readers when it appears.
class AuthErrorBanner extends StatelessWidget {
  /// Creates the banner for [error].
  const new({
    super.key,
    required this.error,
    this.onRetry,
    this.onSignIn,
    this.onResetPassword,
  });

  /// The failure.
  final AuthError error;

  /// Runs the failed action again; shown for [AuthError.networkRequired].
  final VoidCallback? onRetry;

  /// Opens the email sign-in screen; shown for
  /// [AuthError.emailAlreadyInUse].
  final VoidCallback? onSignIn;

  /// Opens the password reset screen; shown for
  /// [AuthError.emailAlreadyInUse].
  final VoidCallback? onResetPassword;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final message = authErrorMessage(l10n, error);
    if (message == null) return const SizedBox.shrink();
    final onRetry = this.onRetry;
    final onSignIn = this.onSignIn;
    final onResetPassword = this.onResetPassword;
    final actions = [
      if (error == AuthError.networkRequired && onRetry != null)
        TextButton(onPressed: onRetry, child: Text(l10n.authTryAgain)),
      if (error == AuthError.emailAlreadyInUse) ...[
        if (onSignIn != null)
          TextButton(onPressed: onSignIn, child: Text(l10n.authSignIn)),
        if (onResetPassword != null)
          TextButton(
            onPressed: onResetPassword,
            child: Text(l10n.authForgotPasswordTitle),
          ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(liveRegion: true, child: FieldError(message: message)),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.spaceXs),
          Wrap(spacing: AppSpacing.spaceSm, children: actions),
        ],
      ],
    );
  }
}
