import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/plan/promo_redeem.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/record/record_pickers.dart'
    show PickerSheetFrame, pickerSheetConstraintsOf;
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Key of the code field.
const Key redeemCodeFieldKey = ValueKey('redeem-code-field');

/// Key of the redeem button.
const Key redeemCodeButtonKey = ValueKey('redeem-code-button');

/// Key of the error line.
const Key redeemCodeErrorKey = ValueKey('redeem-code-error');

/// Key of the success line.
const Key redeemCodeSuccessKey = ValueKey('redeem-code-success');

/// Key of the "Xong" button shown after a success.
const Key redeemCodeDoneKey = ValueKey('redeem-code-done');

/// Opens the redeem-code sheet over the whole app (S55, Story 18.6, FR-69).
Future<void> showRedeemCodeSheet(BuildContext context) =>
    showAppModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: pickerSheetConstraintsOf(context),
      builder: (_) => const RedeemCodeSheet(),
    );

/// The fixed sentence of a redeem failure. None says whether another code
/// exists.
String redeemFailureText(AppLocalizations l10n, RedeemFailure failure) =>
    switch (failure) {
      RedeemFailure.invalid => l10n.planRedeemInvalid,
      RedeemFailure.expired => l10n.planRedeemExpired,
      RedeemFailure.usedUp => l10n.planRedeemUsedUp,
      RedeemFailure.alreadyRedeemed => l10n.planRedeemAlreadyRedeemed,
      RedeemFailure.blocked => l10n.planRedeemBlocked,
      RedeemFailure.rateLimited => l10n.planRedeemRateLimited,
      RedeemFailure.networkRequired => l10n.planApplyOffline,
      RedeemFailure.unknown => l10n.planRedeemUnknown,
    };

/// S55 "Nhập mã ưu đãi": a field for the code (spaces, dashes and lower case
/// are fine), "Đổi mã", and the answer in the sheet: a failure as one fixed
/// sentence, a success as "Đã nhận Premium {n} tháng cho Hộ {tên}" (or "Chọn
/// Hộ để áp" when no household was chosen automatically). Offline the button
/// says "Cần mạng" and is off.
class RedeemCodeSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key});

  @override
  ConsumerState<RedeemCodeSheet> createState() => _RedeemCodeSheetState();
}

class _RedeemCodeSheetState extends ConsumerState<RedeemCodeSheet> {
  final TextEditingController _controller = TextEditingController();
  bool _busy = false;
  RedeemFailure? _failure;
  RedeemOutcome? _outcome;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _redeem() async {
    final code = normalizePromoCode(_controller.text);
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    Result<RedeemOutcome, RedeemFailure> result;
    try {
      final deviceId = await ref.read(deviceIdStoreProvider).read();
      result = await ref
          .read(planEntitlementsRepositoryProvider)
          .redeemCode(code: code, deviceId: deviceId);
    } on Object {
      result = const Err(RedeemFailure.unknown);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (result) {
        case Ok(:final value):
          _outcome = value;
        case Err(:final error):
          _failure = error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final offline =
        ref.watch(isOnlineProvider.select((online) => online.value)) == false;
    final outcome = _outcome;
    final failure = _failure;
    String? householdName;
    if (outcome != null && outcome.appliedHouseholdId != null) {
      final choices = ref.watch(householdChoicesProvider).value ?? const [];
      for (final choice in choices) {
        if (choice.id == outcome.appliedHouseholdId) {
          householdName = choice.name;
        }
      }
    }
    return PickerSheetFrame(
      title: l10n.planRedeemSheetTitle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.spaceMd,
          AppSpacing.spaceSm,
          AppSpacing.spaceMd,
          AppSpacing.spaceMd,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (outcome == null) ...[
              TextField(
                key: redeemCodeFieldKey,
                controller: _controller,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                maxLength: 64,
                onSubmitted: (_) => unawaited(_redeem()),
                decoration: InputDecoration(
                  labelText: l10n.planRedeemFieldLabel,
                  counterText: '',
                ),
              ),
              if (failure != null) ...[
                const SizedBox(height: AppSpacing.spaceSm),
                Text(
                  redeemFailureText(l10n, failure),
                  key: redeemCodeErrorKey,
                  style: AppTypography.bodyMd.copyWith(color: colors.error),
                ),
              ],
              const SizedBox(height: AppSpacing.spaceMd),
              FilledButton(
                key: redeemCodeButtonKey,
                onPressed:
                    offline ||
                        _busy ||
                        normalizePromoCode(_controller.text).isEmpty
                    ? null
                    : () => unawaited(_redeem()),
                child: Text(
                  offline ? l10n.planApplyOffline : l10n.planRedeemButton,
                ),
              ),
            ] else ...[
              Text(
                householdName == null
                    ? l10n.planRedeemSuccessChoose(outcome.months)
                    : l10n.planRedeemSuccess(outcome.months, householdName),
                key: redeemCodeSuccessKey,
                style: AppTypography.bodyLg,
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              FilledButton(
                key: redeemCodeDoneKey,
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.planRedeemDone),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
