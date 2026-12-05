import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/delete_account_flow.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Opens "Rút lại đồng ý" from S34 › Giới thiệu & pháp lý (Story 5.4,
/// CR-1). When the user withdraws consent to data processing there, the
/// sheet closes and the account deletion flow S37 opens, saying first that
/// withdrawing it means deleting the account.
Future<void> showWithdrawConsentSheet(BuildContext context) async {
  final deleteAccount = await showAppModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: pickerSheetConstraintsOf(context),
    builder: (_) => const WithdrawConsentSheet(),
  );
  if (!(deleteAccount ?? false) || !context.mounted) return;
  await showDeleteAccountFlow(context, fromWithdraw: true);
}

/// "Rút lại đồng ý" (`withdraw-consent-sheet`): the two optional consents
/// of S2 as switches, on as the consent state says
/// (`consentStateProvider`), and the row "Rút lại đồng ý xử lý dữ liệu".
///
/// Turning a switch off (or on again) records consent once through the
/// `ConsentRepository` with the new choices and the current terms version:
/// a new record per purpose, the old ones untouched (AD-24). The
/// collection follows the new state (`consentCollectionProvider`). While it
/// saves, both switches are off; when it fails, the switch goes back and
/// the sheet says why ("Cần mạng để lưu lựa chọn của bạn." offline).
///
/// The core purpose cannot be switched off: its row closes the sheet with
/// `true`, which leads to deleting the account (CR-1).
class WithdrawConsentSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key = const ValueKey('withdraw-consent-sheet')});

  @override
  ConsumerState<WithdrawConsentSheet> createState() =>
      _WithdrawConsentSheetState();
}

class _WithdrawConsentSheetState extends ConsumerState<WithdrawConsentSheet> {
  /// The choices being saved, or saved and not in the consent state yet.
  ConsentChoices? _saving;
  bool _busy = false;
  Failure? _failure;

  ConsentChoices _stateChoices() {
    final state = ref.read(consentStateProvider).value;
    return ConsentChoices(
      analytics: state?.analyticsEnabled ?? false,
      errorReports: state?.errorReportsEnabled ?? false,
    );
  }

  Future<void> _save(ConsentChoices choices) async {
    final state = ref.read(consentStateProvider).value;
    if (_busy || state == null) return;
    final locale = Localizations.localeOf(context).languageCode;
    setState(() {
      _busy = true;
      _saving = choices;
      _failure = null;
    });
    final result = await ref
        .read(consentRepositoryProvider)
        .record(
          choices: choices,
          policyVersion: state.policy.version,
          locale: locale,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (result) {
        case Ok():
          // Shown until the new records arrive.
          if (_stateChoices() == choices) _saving = null;
        case Err(:final error):
          _saving = null;
          _failure = error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final loaded = ref.watch(
      consentStateProvider.select((state) => state.value != null),
    );
    ref.listen(consentStateProvider, (_, _) {
      if (!_busy && _saving != null) setState(() => _saving = null);
    });
    final shown = _saving ?? _stateChoicesWatched(ref);
    final enabled = loaded && !_busy;
    final failure = _failure;
    return PickerSheetFrame(
      title: l10n.withdrawConsentTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.withdrawConsentBody,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          _ConsentSwitch(
            key: const ValueKey('withdraw-consent-analytics'),
            title: l10n.consentAnalyticsTitle,
            subtitle: l10n.consentAnalyticsBody,
            value: shown.analytics,
            onChanged: enabled
                ? (value) => unawaited(
                    _save(
                      ConsentChoices(
                        analytics: value,
                        errorReports: shown.errorReports,
                      ),
                    ),
                  )
                : null,
          ),
          _ConsentSwitch(
            key: const ValueKey('withdraw-consent-error-reports'),
            title: l10n.consentErrorReportsTitle,
            subtitle: l10n.consentErrorReportsBody,
            value: shown.errorReports,
            onChanged: enabled
                ? (value) => unawaited(
                    _save(
                      ConsentChoices(
                        analytics: shown.analytics,
                        errorReports: value,
                      ),
                    ),
                  )
                : null,
          ),
          if (failure != null) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            Semantics(
              liveRegion: true,
              child: FieldError(
                key: const ValueKey('withdraw-consent-error'),
                message: consentFailureMessage(l10n, failure),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.spaceSm),
          PickerRow(
            key: const ValueKey('withdraw-consent-core'),
            title: l10n.withdrawConsentCoreTitle,
            subtitle: l10n.withdrawConsentCoreBody,
            leading: Icon(Symbols.no_accounts_rounded, color: colors.error),
            trailing: Icon(
              Symbols.chevron_right_rounded,
              color: colors.onSurfaceVariant,
            ),
            enabled: !_busy,
            onTap: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
  }

  ConsentChoices _stateChoicesWatched(WidgetRef ref) => ref.watch(
    consentStateProvider.select(
      (state) => ConsentChoices(
        analytics: state.value?.analyticsEnabled ?? false,
        errorReports: state.value?.errorReportsEnabled ?? false,
      ),
    ),
  );
}

/// One switch of the sheet, as on S2: a DESIGN `toggle-switch` in a list
/// row with [title] and [subtitle].
class _ConsentSwitch extends StatelessWidget {
  const new({
    super.key,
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
