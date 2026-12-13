import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/household/create_household_screen.dart'
    show currencyChoiceLabel;
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the dialog that adds a currency or edits rates.
const ValueKey<String> currencyRatesDialogKey = ValueKey(
  'household-settings-rates-dialog',
);

/// Key of the button that saves the rates of the dialog.
const ValueKey<String> currencyRatesSaveKey = ValueKey(
  'household-settings-rates-save',
);

/// Key of the chooser of the currency to add.
const ValueKey<String> currencyRatesPickKey = ValueKey(
  'household-settings-currency-pick',
);

/// The key of the rate field of currency [code] in the dialog.
ValueKey<String> currencyRateFieldKey(String code) =>
    ValueKey('household-settings-rate-field-$code');

/// The key of the row of secondary currency [code].
ValueKey<String> currencyRateRowKey(String code) =>
    ValueKey('household-settings-currency-row-$code');

/// The key of the row value of secondary currency [code].
ValueKey<String> currencyRateValueKey(String code) =>
    ValueKey('household-settings-currency-value-$code');

/// "Tiền tệ phụ" on S23 (Story 7.8, FR-11): the read-only main currency,
/// then each secondary currency with its current rate. The owner
/// ([canManage]) adds a currency with its rate, edits one rate by tapping
/// its row, or opens every rate with "Cập nhật mọi tỷ giá"; a rate changes
/// only when the owner saves the dialog. Everyone else sees the values only.
///
/// The rate is a decimal string (AD-10), never a `double`: what the owner
/// types goes through [normalizeRateInput]. It applies to new transactions
/// and accounts; saved ones keep their own rate.
class CurrencyRatesSection extends ConsumerWidget {
  /// Creates the section of household [householdId] whose main currency is
  /// [mainCurrency].
  const new({
    super.key,
    required this.householdId,
    required this.mainCurrency,
    required this.canManage,
  });

  /// The household.
  final String householdId;

  /// The main currency, shown read only.
  final String mainCurrency;

  /// Whether the user may change the rates (the owner).
  final bool canManage;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    required Map<String, String> current,
    required List<String> codes,
    required bool adding,
    required String title,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    final saved = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => _RatesDialog(
        title: title,
        mainCurrency: mainCurrency,
        current: current,
        codes: codes,
        addable: adding ? addableCurrencies(mainCurrency, current.keys) : null,
      ),
    );
    if (saved == null) return;
    final result = await ref
        .read(currencyRatesRepositoryProvider)
        .saveRates(householdId, saved);
    if (result case Err(:final error)) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final rates = ref.watch(currencyRatesProvider).value ?? const {};
    final language = ref.watch(appLanguageProvider);
    final goldTypes = ref.watch(householdGoldTypesProvider).value ?? const [];
    final codes = [
      for (final code in secondaryCurrencyChoices)
        if (rates.containsKey(code)) code,
    ];
    final symbol = currencySymbolOf(mainCurrency);
    final addable = addableCurrencies(mainCurrency, rates.keys);

    Widget row({
      required String label,
      required String value,
      Key? key,
      Key? valueKey,
      VoidCallback? onTap,
      String? helper,
    }) => SettingsRow(
      key: key,
      label: label,
      value: value,
      valueKey: valueKey,
      onTap: onTap,
      helper: helper,
    );

    return SettingsGroup(
      title: l10n.householdSettingsCurrencyGroup,
      action: !canManage
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                TonalButton.icon(
                  key: const ValueKey('household-settings-gold-add'),
                  expand: true,
                  onPressed: () => unawaited(
                    context.push<String>(AppRoutes.newGoldTypeLocation()),
                  ),
                  icon: const Icon(Symbols.add_rounded),
                  label: Text(l10n.householdSettingsAddGoldType),
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                if (addable.isNotEmpty)
                  TonalButton.icon(
                    key: const ValueKey('household-settings-currency-add'),
                    expand: true,
                    onPressed: () => unawaited(
                      _edit(
                        context,
                        ref,
                        current: rates,
                        codes: const [],
                        adding: true,
                        title: l10n.householdSettingsRatesAddTitle,
                      ),
                    ),
                    icon: const Icon(Symbols.add_rounded),
                    label: Text(l10n.householdSettingsAddCurrency),
                  ),
                if (addable.isNotEmpty && codes.isNotEmpty)
                  const SizedBox(height: AppSpacing.spaceSm),
                if (codes.isNotEmpty)
                  TonalButton(
                    key: const ValueKey(
                      'household-settings-currency-update-all',
                    ),
                    expand: true,
                    onPressed: () => unawaited(
                      _edit(
                        context,
                        ref,
                        current: rates,
                        codes: codes,
                        adding: false,
                        title: l10n.householdSettingsRatesUpdateTitle,
                      ),
                    ),
                    child: Text(l10n.householdSettingsUpdateAllRates),
                  ),
              ],
            ),
      rows: [
        row(
          key: const ValueKey('household-settings-main-currency'),
          label: l10n.householdSettingsMainCurrency,
          value: currencyChoiceLabel(l10n, mainCurrency),
          valueKey: const ValueKey('household-settings-main-currency-value'),
          helper: l10n.householdSettingsMainCurrencyHelper,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.spaceMd,
            AppSpacing.spaceMd,
            AppSpacing.spaceMd,
            AppSpacing.spaceXs,
          ),
          child: Semantics(
            header: true,
            child: Text(
              l10n.householdSettingsCurrenciesTitle,
              style: AppTypography.bodyLg.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        if (codes.isEmpty)
          Padding(
            key: const ValueKey('household-settings-currencies-empty'),
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Text(
              l10n.householdSettingsCurrenciesEmpty,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        for (final code in codes)
          row(
            key: currencyRateRowKey(code),
            label: currencyChoiceLabel(l10n, code),
            value: l10n.householdSettingsRateValue(code, rates[code]!, symbol),
            valueKey: currencyRateValueKey(code),
            onTap: canManage
                ? () => unawaited(
                    _edit(
                      context,
                      ref,
                      current: rates,
                      codes: [code],
                      adding: false,
                      title: l10n.householdSettingsRateEditTitle(code),
                    ),
                  )
                : null,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.spaceMd,
            AppSpacing.spaceMd,
            AppSpacing.spaceMd,
            AppSpacing.spaceXs,
          ),
          child: Semantics(
            header: true,
            child: Text(
              l10n.householdSettingsGoldTypesTitle,
              style: AppTypography.bodyLg.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        if (goldTypes.isEmpty)
          Padding(
            key: const ValueKey('household-settings-gold-types-empty'),
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Text(
              l10n.householdSettingsGoldTypesEmpty,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        for (final type in goldTypes)
          row(
            key: ValueKey('household-settings-gold-row-${type.code}'),
            label: type.label,
            value: l10n.householdSettingsGoldTypeValue(
              _goldPriceText(type, mainCurrency, language),
              goldUnitSymbol(type.unit, language),
            ),
            valueKey: ValueKey('household-settings-gold-value-${type.code}'),
            onTap: canManage
                ? () => unawaited(
                    context.push<String>(AppRoutes.editGoldType(type.code)),
                  )
                : null,
          ),
      ],
    );
  }
}

/// The conversion price of one unit of [type] in [mainCurrency], such as
/// "8.520.000 ₫".
String _goldPriceText(
  GoldType type,
  String mainCurrency,
  AppLanguage language,
) {
  var unit = 1;
  for (var i = 0; i < minorDigitsOf(type.code); i++) {
    unit *= 10;
  }
  return switch (convertMoney(
    Money(unit, type.code),
    rate: goldRateOf(type),
    toCurrency: mainCurrency,
  )) {
    Ok(:final value) => formatMoney(value, language),
    _ => goldRateOf(type),
  };
}

/// The dialog of the owner: a rate field for each of [codes] prefilled from
/// [current], plus, when [addable] is given, a chooser of the currency to
/// add with its own field. "Lưu" closes it with the rates to write (only
/// valid ones, in canonical form); nothing is written before that.
class _RatesDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.mainCurrency,
    required this.current,
    required this.codes,
    required this.addable,
  });

  final String title;
  final String mainCurrency;
  final Map<String, String> current;
  final List<String> codes;
  final List<String>? addable;

  @override
  State<_RatesDialog> createState() => _RatesDialogState();
}

class _RatesDialogState extends State<_RatesDialog> {
  final Map<String, TextEditingController> _controllers = {};
  String? _added;
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    for (final code in widget.codes) {
      _controllers[code] = TextEditingController(text: widget.current[code]);
    }
    _added = widget.addable?.firstOrNull;
    final added = _added;
    if (added != null) _controllers[added] = TextEditingController();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  List<String> get _shown => [...widget.codes, ?_added];

  void _pick(String? code) {
    if (code == null || code == _added) return;
    setState(() {
      final old = _added;
      if (old != null) _controllers.remove(old)?.dispose();
      _added = code;
      _controllers[code] = TextEditingController();
    });
  }

  void _save() {
    final rates = <String, String>{};
    for (final code in _shown) {
      final rate = normalizeRateInput(_controllers[code]!.text);
      if (rate == null) {
        setState(() => _showErrors = true);
        return;
      }
      rates[code] = rate;
    }
    Navigator.of(context).pop(rates);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final symbol = currencySymbolOf(widget.mainCurrency);
    final addable = widget.addable;
    return AlertDialog(
      key: currencyRatesDialogKey,
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.householdSettingsRatesHelper,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            if (addable != null) ...[
              DropdownButtonFormField<String>(
                icon: const Icon(Symbols.chevron_right_rounded),
                key: currencyRatesPickKey,
                initialValue: _added,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.householdSettingsCurrencyPick,
                ),
                items: [
                  for (final code in addable)
                    DropdownMenuItem(
                      value: code,
                      child: Text(currencyChoiceLabel(l10n, code)),
                    ),
                ],
                onChanged: _pick,
              ),
              const SizedBox(height: AppSpacing.spaceMd),
            ],
            for (final code in _shown) ...[
              TextField(
                key: currencyRateFieldKey(code),
                controller: _controllers[code],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: l10n.householdSettingsRateFieldLabel(code, symbol),
                  errorText:
                      _showErrors &&
                          normalizeRateInput(_controllers[code]!.text) == null
                      ? l10n.householdSettingsRateInvalid
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: currencyRatesSaveKey,
          onPressed: _shown.isEmpty ? null : _save,
          child: Text(l10n.householdSettingsRatesSave),
        ),
      ],
    );
  }
}
