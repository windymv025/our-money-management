import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_error_banner.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/auth/sign_in_controller.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// S1: the app name and three ways in, in this order: "Tiếp tục với
/// Google", "Đăng nhập bằng email", "Tạo tài khoản bằng email". On web,
/// "Máy dùng chung" applies to all three.
class SignInScreen extends ConsumerWidget {
  /// Creates S1.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final state = ref.watch(signInControllerProvider);
    final controller = ref.read(signInControllerProvider.notifier);
    final isWeb = ref.watch(isWebProvider);
    final busy = state.busy;
    final error = state.errorOf(SignInAction.google);

    void open(String location) {
      controller.clearError();
      context.go(location);
    }

    return AuthPage(
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.appTitle,
            style: AppTypography.displayLgMobile.copyWith(
              color: colors.primary,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Text(
          l10n.authTagline,
          style: AppTypography.bodyLg.copyWith(color: colors.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.spaceXl),
        FilledButton(
          onPressed: busy
              ? null
              : () => unawaited(controller.signInWithGoogle()),
          child: ButtonLabel(
            l10n.authContinueWithGoogle,
            busy: state.running == SignInAction.google,
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSmMd),
        TonalButton(
          expand: true,
          onPressed: busy ? null : () => open(AppRoutes.signInEmail),
          child: ButtonLabel(l10n.authSignInWithEmail),
        ),
        const SizedBox(height: AppSpacing.spaceSmMd),
        TextButton(
          onPressed: busy ? null : () => open(AppRoutes.signInCreate),
          child: ButtonLabel(l10n.authCreateAccountWithEmail),
        ),
        if (isWeb) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          FocusRing(
            borderRadius: const BorderRadius.all(
              Radius.circular(AppRadius.base),
            ),
            child: CheckboxListTile(
              value: state.sharedDevice,
              onChanged: busy
                  ? null
                  : (value) =>
                        controller.setSharedDevice(value: value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.authSharedDevice,
                style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
              ),
              subtitle: Text(
                l10n.authSharedDeviceDescription,
                style: AppTypography.bodySm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          AuthErrorBanner(
            error: error,
            onRetry: () => unawaited(controller.retry()),
          ),
        ],
      ],
    );
  }
}
