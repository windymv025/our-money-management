import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/recent_sign_in_dialog.dart';

/// Runs the admin Command [call]; when the server asks for a recent sign-in
/// ([AdminFailure.reauth]) it opens the sign-in-again dialog and runs [call]
/// once more, once (Story 18.3, AD-34). Answers the last result, or the
/// `reauth` failure when the user closes the dialog.
Future<Result<T, AdminFailure>> runAdminWithReauth<T>(
  BuildContext context,
  WidgetRef ref,
  Future<Result<T, AdminFailure>> Function() call,
) async {
  final first = await call();
  if (first case Err(error: AdminFailure.reauth)) {
    if (!context.mounted) return first;
    final l10n = AppLocalizations.of(context);
    Result<T, AdminFailure>? retried;
    final answer = await showDialog<Result<void, Failure>>(
      context: context,
      builder: (_) => RecentSignInConfirmDialog(
        keyPrefix: 'admin-reauth',
        title: l10n.adminReauthTitle,
        body: l10n.adminReauthBody,
        reauthBody: l10n.adminReauthWhy,
        confirmLabel: l10n.adminReauthConfirm,
        send: () async {
          // The new sign-in carries a new `auth_time`: renew the token, then
          // retry once.
          await ref.read(adminApiProvider).hasAdminClaim(refresh: true);
          final result = await call();
          retried = result;
          return switch (result) {
            Err(error: AdminFailure.reauth) => const Err(
              RecentSignInRequiredFailure(),
            ),
            _ => const Ok(null),
          };
        },
      ),
    );
    return answer == null ? first : retried ?? first;
  }
  return first;
}
