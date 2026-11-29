import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/auth/password_field.dart'
    show fieldErrorBuilder;
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/household/create_household_controller.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The name of [currency] in a choice of main currency, with its symbol.
String currencyChoiceLabel(AppLocalizations l10n, String currency) =>
    switch (currency) {
      'VND' => l10n.currencyNameVnd,
      'USD' => l10n.currencyNameUsd,
      'EUR' => l10n.currencyNameEur,
      _ => currency,
    };

/// The error under the name field for [error].
String householdNameErrorMessage(
  AppLocalizations l10n,
  HouseholdNameError error,
) => switch (error) {
  HouseholdNameError.empty => l10n.createHouseholdNameEmpty,
  HouseholdNameError.tooLong => l10n.createHouseholdNameTooLong(
    householdNameMaxLength,
  ),
};

/// The message S3 shows when creating the household failed with [failure].
String createHouseholdFailureMessage(AppLocalizations l10n, Failure failure) =>
    switch (failure) {
      NetworkRequiredFailure() => l10n.createHouseholdNetworkRequired,
      _ => l10n.createHouseholdFailed,
    };

/// S3: create the user's first household (FR-3), after consent when the
/// user belongs to no household.
///
/// The household name (checked when "Tạo Hộ" is tapped, the error under the
/// field), the day each period starts on (1 to 28, day 1 by default) and the
/// main currency (VND by default); the creator becomes the owner, and the
/// default categories come in the language the app is shown in. Needs a
/// connection: offline it says so, with "Thử lại". "Tôi có mã mời" leads to
/// joining with an invite code, which comes in a later story. No top bar
/// and no way back.
class CreateHouseholdScreen extends ConsumerStatefulWidget {
  /// Creates S3.
  const new({super.key});

  @override
  ConsumerState<CreateHouseholdScreen> createState() =>
      _CreateHouseholdScreenState();
}

class _CreateHouseholdScreenState extends ConsumerState<CreateHouseholdScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  CreateHouseholdController get _controller =>
      ref.read(createHouseholdControllerProvider.notifier);

  Future<void> _submit() async {
    if (ref.read(createHouseholdControllerProvider).busy) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    final language =
        AppLanguage.fromCode(Localizations.localeOf(context).languageCode) ??
        AppLanguage.vi;
    await _controller.submit(name: _name.text, language: language);
  }

  void _showInviteLater(AppLocalizations l10n) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.createHouseholdInviteLater)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final state = ref.watch(createHouseholdControllerProvider);
    final busy = state.busy;
    final failure = state.failure;
    final choiceStyle = AppTypography.bodyLg.copyWith(color: colors.onSurface);

    return AuthPage(
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.createHouseholdTitle,
            style: AppTypography.headlineMd.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Text(
          l10n.createHouseholdIntro,
          style: AppTypography.bodyLg.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        Form(
          key: _form,
          child: TextFormField(
            controller: _name,
            enabled: !busy,
            decoration: InputDecoration(
              labelText: l10n.createHouseholdNameLabel,
              helperText: l10n.createHouseholdNameHelper,
            ),
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            validator: (value) {
              final error = validateHouseholdName(value ?? '');
              return error == null
                  ? null
                  : householdNameErrorMessage(l10n, error);
            },
            errorBuilder: fieldErrorBuilder,
            onFieldSubmitted: (_) => unawaited(_submit()),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        DropdownButtonFormField<int>(
          key: const ValueKey('create-household-period'),
          initialValue: state.periodStartDay,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.createHouseholdPeriodLabel,
            helperText: l10n.createHouseholdPeriodHelper,
            helperMaxLines: 3,
          ),
          items: [
            for (final day in periodStartDays)
              DropdownMenuItem(
                value: day,
                child: Text(
                  l10n.createHouseholdPeriodDay(day),
                  style: choiceStyle,
                ),
              ),
          ],
          onChanged: busy
              ? null
              : (day) {
                  if (day != null) _controller.setPeriodStartDay(day);
                },
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        DropdownButtonFormField<String>(
          key: const ValueKey('create-household-currency'),
          initialValue: state.mainCurrency,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.createHouseholdCurrencyLabel,
          ),
          items: [
            for (final currency in mainCurrencyChoices)
              DropdownMenuItem(
                value: currency,
                child: Text(
                  currencyChoiceLabel(l10n, currency),
                  style: choiceStyle,
                ),
              ),
          ],
          onChanged: busy
              ? null
              : (currency) {
                  if (currency != null) _controller.setMainCurrency(currency);
                },
        ),
        if (failure != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          CreateHouseholdErrorBanner(
            failure: failure,
            onRetry: () => unawaited(_submit()),
          ),
        ],
        const SizedBox(height: AppSpacing.spaceLg),
        FilledButton(
          onPressed: busy ? null : () => unawaited(_submit()),
          child: ButtonLabel(l10n.createHouseholdSubmit, busy: busy),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        TextButton(
          onPressed: busy ? null : () => _showInviteLater(l10n),
          child: Text(l10n.createHouseholdHaveInvite),
        ),
      ],
    );
  }
}

/// A failure to create the household, as a DESIGN `field-error`, with
/// "Thử lại" ([onRetry]) when the device is offline. Announced to screen
/// readers when it appears.
class CreateHouseholdErrorBanner extends StatelessWidget {
  /// Creates the banner for [failure].
  const new({super.key, required this.failure, this.onRetry});

  /// Why creating failed.
  final Failure failure;

  /// Tries again with the same household ID; shown for
  /// [NetworkRequiredFailure].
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
          child: FieldError(
            message: createHouseholdFailureMessage(l10n, failure),
          ),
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
