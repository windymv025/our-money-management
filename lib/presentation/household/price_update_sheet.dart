import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/market_rates.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/gold/price_freshness.dart';
import 'package:our_money/presentation/household/create_household_screen.dart'
    show currencyChoiceLabel;
import 'package:our_money/presentation/record/record_pickers.dart'
    show PickerRow, PickerSheetFrame, pickerSheetConstraintsOf;
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Key of S53, the price update sheet.
const ValueKey<String> priceUpdateSheetKey = ValueKey('price-update-sheet');

/// Key of the "Áp dụng N giá" button of S53.
const ValueKey<String> priceUpdateApplyKey = ValueKey('price-update-apply');

/// Key of the auto-apply switch row of S53.
const ValueKey<String> priceUpdateAutoApplyKey = ValueKey(
  'price-update-auto-apply',
);

/// The key of the row of the currency or gold type [code] in S53.
ValueKey<String> priceUpdateRowKey(String code) =>
    ValueKey('price-update-row-$code');

/// Opens S53 (Story 16.4) over the whole app. Only the owner opens it from
/// S23 and the S24 strip.
Future<void> showPriceUpdateSheet(BuildContext context) =>
    showAppModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: pickerSheetConstraintsOf(context),
      builder: (_) => const PriceUpdateSheet(),
    );

/// S53, "Cập nhật giá": the rows whose market price differs from the
/// current one, each selectable unless its price is too old or missing (a
/// reason line says why), "Áp dụng N giá", and the owner's switch "Tự áp dụng
/// giá thị trường".
///
/// A market price is a suggestion: nothing changes before "Áp dụng", and a
/// stored transaction never changes.
class PriceUpdateSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key});

  @override
  ConsumerState<PriceUpdateSheet> createState() => _PriceUpdateSheetState();
}

class _PriceUpdateSheetState extends ConsumerState<PriceUpdateSheet> {
  /// Codes the owner took out of the selection; every other selectable row
  /// is selected, new rows included.
  final Set<String> _deselected = {};
  bool _busy = false;

  void _toggle(String code) => setState(() {
    if (!_deselected.remove(code)) _deselected.add(code);
  });

  Future<void> _apply(List<PriceSuggestion> chosen) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final useCases = ref.read(goldTypeUseCasesProvider);
    if (useCases == null) return;
    setState(() => _busy = true);
    final result = await useCases.applyMarketPrices(
      chosen,
      ref.read(currencyRatesRepositoryProvider),
    );
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        navigator.pop();
        messenger
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.priceApplied(value))));
      case Err(:final error):
        setState(() => _busy = false);
        messenger
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    }
  }

  Future<void> _setAutoApply(bool value) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final householdId = ref.read(
      currentHouseholdProvider.select((household) => household.value?.id),
    );
    if (householdId == null) return;
    final result = await ref
        .read(currencyRatesRepositoryProvider)
        .setAutoApply(householdId, value);
    if (result case Err(:final error)) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final rows = ref.watch(priceSuggestionsProvider);
    final snapshot = ref.watch(marketSnapshotProvider).value;
    final autoApply = ref.watch(autoApplyMarketPricesProvider).value ?? false;
    final goldTypes = ref.watch(goldTypesByCodeProvider);
    final main = ref.watch(
      currentHouseholdProvider.select(
        (household) => household.value?.mainCurrency,
      ),
    );
    final expired =
        priceFreshness(snapshot?.updatedAt, ref.watch(appClockProvider)()) ==
        PriceFreshness.expired;
    // Turning it off is always possible; turning it on needs a snapshot that
    // exists and is at most 72 hours old.
    final canTurnOn =
        snapshot != null &&
        !snapshot.isEmpty &&
        snapshot.updatedAt != null &&
        !expired;
    final chosen = [
      for (final row in rows)
        if (row.selectable && !_deselected.contains(row.code)) row,
    ];
    final secondary = AppTypography.bodyMd.copyWith(
      color: colors.onSurfaceVariant,
    );

    String subtitleOf(PriceSuggestion row) {
      if (row.blocked == SuggestionBlock.noPrice) {
        return l10n.priceSheetReasonNoPrice;
      }
      final change = l10n.priceSheetRowChange(
        unitPriceText(row.code, row.currentRate, main ?? '', language),
        unitPriceText(row.code, row.marketRate!, main ?? '', language),
      );
      return switch (row.blocked) {
        SuggestionBlock.expired => '$change\n${l10n.priceSheetReasonExpired}',
        _ when row.freshness == PriceFreshness.stale =>
          '$change · ${l10n.priceStaleTag}',
        _ => change,
      };
    }

    return PickerSheetFrame(
      key: priceUpdateSheetKey,
      title: l10n.priceSheetTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.priceSheetIntro, style: secondary),
          const SizedBox(height: AppSpacing.spaceSm),
          if (snapshot == null || snapshot.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceMd),
              child: Text(
                l10n.priceSheetNoSnapshot,
                key: const ValueKey('price-update-no-snapshot'),
                style: secondary,
              ),
            )
          else if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceMd),
              child: Text(
                l10n.priceSheetEmpty,
                key: const ValueKey('price-update-empty'),
                style: secondary,
              ),
            ),
          for (final row in rows)
            PickerRow(
              key: priceUpdateRowKey(row.code),
              title: row.isGold
                  ? (goldTypes[row.code]?.label ?? row.code)
                  : currencyChoiceLabel(l10n, row.code),
              subtitle: subtitleOf(row),
              selected: row.selectable && !_deselected.contains(row.code),
              enabled: row.selectable,
              onTap: () => _toggle(row.code),
            ),
          const SizedBox(height: AppSpacing.spaceMd),
          TonalButton(
            key: priceUpdateApplyKey,
            expand: true,
            onPressed: chosen.isEmpty || _busy
                ? null
                : () => unawaited(_apply(chosen)),
            child: Text(l10n.priceSheetApply(chosen.length)),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          SettingsRow(
            key: priceUpdateAutoApplyKey,
            icon: Symbols.autorenew_rounded,
            label: l10n.priceSheetAutoApply,
            helper: expired
                ? l10n.priceSheetAutoApplyExpired
                : l10n.priceSheetAutoApplyHelper,
            switchValue: autoApply,
            onSwitchChanged: autoApply || canTurnOn
                ? (value) => unawaited(_setAutoApply(value))
                : null,
          ),
        ],
      ),
    );
  }
}
