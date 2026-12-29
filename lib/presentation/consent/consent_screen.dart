import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/consent/consent_controller.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// S2: consent to the processing of personal data (CR-1, CR-2), between
/// sign-in and the app.
///
/// Says which sensitive data is processed, for what, and where it is stored
/// (outside Vietnam), links to the privacy policy, offers two optional
/// switches (usage statistics, error reports; off unless the user turned
/// them on before), and records consent with the one main button. No top
/// bar and no way back: the app opens only after consent.
class ConsentScreen extends ConsumerWidget {
  /// Creates S2.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final state = ref.watch(consentControllerProvider);
    final controller = ref.read(consentControllerProvider.notifier);
    // Terms from before the web ads do not name them.
    final namesWebAds = ref.watch(
      consentStateProvider.select((s) => s.value?.policy.namesWebAds ?? false),
    );
    final busy = state.busy;
    final failure = state.failure;
    final locale = Localizations.localeOf(context).languageCode;
    final body = AppTypography.bodyMd.copyWith(color: colors.onSurface);
    final heading = AppTypography.labelLg.copyWith(color: colors.onSurface);

    return AuthPage(
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.consentTitle,
            style: AppTypography.headlineMd.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        Text(
          l10n.consentSensitiveData,
          style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        Semantics(
          header: true,
          child: Text(l10n.consentPurposeHeading, style: heading),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        Text(l10n.consentPurposeBody, style: body),
        const SizedBox(height: AppSpacing.spaceMd),
        Semantics(
          header: true,
          child: Text(l10n.consentStorageHeading, style: heading),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        Text(l10n.consentStorageBody, style: body),
        if (namesWebAds) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          Semantics(
            header: true,
            child: Text(l10n.consentAdsHeading, style: heading),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(l10n.consentAdsBody, style: body),
        ],
        const SizedBox(height: AppSpacing.spaceSm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          // One node, announced as a link that opens outside the app.
          child: MergeSemantics(
            child: Semantics(
              link: true,
              child: TextButton.icon(
                onPressed: () => unawaited(openPrivacyPolicy(context, ref)),
                icon: const Icon(Symbols.open_in_new_rounded),
                label: Text(l10n.consentPolicyLink),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        Semantics(
          header: true,
          child: Text(
            l10n.consentOptionalHeading,
            style: AppTypography.labelLg.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        _ConsentSwitch(
          title: l10n.consentAnalyticsTitle,
          subtitle: l10n.consentAnalyticsBody,
          value: state.choices.analytics,
          onChanged: busy
              ? null
              : (value) => controller.setAnalytics(value: value),
        ),
        _ConsentSwitch(
          title: l10n.consentErrorReportsTitle,
          subtitle: l10n.consentErrorReportsBody,
          value: state.choices.errorReports,
          onChanged: busy
              ? null
              : (value) => controller.setErrorReports(value: value),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        Text(l10n.consentCoreNote, style: body),
        const SizedBox(height: AppSpacing.spaceSm),
        Text(
          l10n.consentVietnamesePrevails,
          style: AppTypography.bodySm.copyWith(color: colors.onSurfaceVariant),
        ),
        if (failure != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          ConsentErrorBanner(
            failure: failure,
            onRetry: () => unawaited(controller.retry()),
          ),
        ],
        const SizedBox(height: AppSpacing.spaceLg),
        FilledButton(
          onPressed: busy ? null : () => unawaited(controller.submit(locale)),
          child: ButtonLabel(l10n.consentAgree, busy: busy),
        ),
      ],
    );
  }
}

/// Opens the privacy policy ([privacyPolicyUrlProvider]:
/// `config/app.privacy_policy_url`, otherwise `<web origin>/privacy/`) in
/// the browser, or says "Chưa mở được chính sách bảo mật" when there is no
/// address or the browser fails. From S2, S34 (Story 5.4) and S8 (Story
/// 5.5).
Future<void> openPrivacyPolicy(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final url = ref.read(privacyPolicyUrlProvider);
  var opened = false;
  if (url != null) {
    try {
      opened = await ref.read(linkOpenerProvider)(url);
    } on Object {
      opened = false;
    }
  }
  if (opened || !messenger.mounted) return;
  messenger.showSnackBar(
    SnackBar(content: Text(l10n.consentPolicyUnavailable)),
  );
}

/// One optional switch of S2, as a DESIGN `toggle-switch` in a list row
/// with [title] and [subtitle].
class _ConsentSwitch extends StatelessWidget {
  const new({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return FocusRing(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        contentPadding: EdgeInsets.zero,
        title: Text(
          title,
          style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
        ),
        subtitle: Text(
          subtitle,
          style: AppTypography.bodySm.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// The message S2 shows when saving the consent failed with [failure].
String consentFailureMessage(AppLocalizations l10n, Failure failure) =>
    switch (failure) {
      NetworkRequiredFailure() => l10n.consentNetworkRequired,
      ConsentRequiredFailure() => failureMessage(l10n, failure),
      _ => l10n.consentSaveFailed,
    };

/// A failure to save the consent, as a DESIGN `field-error`, with "Thử lại"
/// ([onRetry]) when the device is offline. Announced to screen readers when
/// it appears.
class ConsentErrorBanner extends StatelessWidget {
  /// Creates the banner for [failure].
  const new({super.key, required this.failure, this.onRetry});

  /// Why saving failed.
  final Failure failure;

  /// Saves the same choices again; shown for [NetworkRequiredFailure].
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onRetry = this.onRetry;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: FieldError(message: consentFailureMessage(l10n, failure)),
        ),
        if (failure is NetworkRequiredFailure && onRetry != null) ...[
          const SizedBox(height: AppSpacing.spaceXs),
          Wrap(
            spacing: AppSpacing.spaceSm,
            children: [
              TextButton(onPressed: onRetry, child: Text(l10n.authTryAgain)),
            ],
          ),
        ],
      ],
    );
  }
}
