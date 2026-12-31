import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/market_rates.dart';
import 'package:our_money/domain/money/market_snapshot.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/password_field.dart'
    show fieldErrorBuilder;
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';
import 'package:our_money/presentation/gold/price_freshness.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// S54, the gold type editor (Story 16.2, FR-67): the name, the unit
/// (Chỉ, Lượng (cây), Gram), the price source (a product of the market
/// snapshot, or "Chỉ nhập tay") and the conversion price for one unit, which
/// a source fills in with its market price in that unit.
///
/// With [code] it edits that gold type: the unit is locked, with the note
/// "Không đổi được đơn vị sau khi tạo". With [private] it is the variant
/// "Loại vàng riêng", saved for the signed-in member only through the
/// ledger writer, with a note that nobody else, the owner included, sees it.
/// Saving closes the screen with the code of the gold type, so the form that
/// opened it can choose it.
///
/// A household gold type needs the right to manage accounts (the owner); a
/// private one the right to manage own private funds. Without it the save
/// button stays off.
class GoldTypeEditorScreen extends ConsumerStatefulWidget {
  /// Creates S54 for a new gold type, or for the gold type [code].
  const new({super.key, this.code, this.private = false});

  /// The gold type edited, or `null` to create one.
  final String? code;

  /// Whether the gold type is a private one (new ones only; an edited one
  /// is private when it is one of the member's private types).
  final bool private;

  @override
  ConsumerState<GoldTypeEditorScreen> createState() =>
      _GoldTypeEditorScreenState();
}

class _GoldTypeEditorScreenState extends ConsumerState<GoldTypeEditorScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _price = TextEditingController();
  GoldUnit _unit = GoldUnit.chi;

  /// The market price the type follows, or `null` for "Chỉ nhập tay".
  String? _priceKey;

  /// What the source last put in the price field: a price the user has not
  /// touched follows the unit.
  String? _filledPrice;
  bool _loaded = false;
  bool _busy = false;
  Failure? _failure;

  bool get _editing => widget.code != null;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  GoldType? _typeOf(List<GoldType> shared, List<GoldType> private) =>
      widget.code == null
      ? null
      : lookupGoldType(widget.code!, shared, private);

  /// The market price of the chosen source for one [_unit] in the main
  /// currency; `null` without a source, a price, or one at most 72 hours old.
  MarketQuote? _quote() {
    final main = ref.read(currentHouseholdProvider).value?.mainCurrency;
    final snapshot = ref.read(marketSnapshotProvider).value;
    final key = _priceKey;
    if (main == null || snapshot == null || key == null) return null;
    final quote = marketRateToMain(
      snapshot,
      mainCurrency: main,
      priceKey: key,
      unit: _unit,
      vndRate: ref.read(currencyRatesProvider).value?['VND'],
    );
    if (quote == null) return null;
    final now = ref.read(appClockProvider)();
    return priceFreshness(quote.fetchedAt, now) == PriceFreshness.expired
        ? null
        : quote;
  }

  /// Puts the market price in the field. Without one, a price filled in
  /// before is cleared: it was for another product or unit.
  void _fillPrice() {
    final quote = _quote();
    if (quote == null) {
      if (_filledPrice != null && _price.text == _filledPrice) _price.clear();
      _filledPrice = null;
      return;
    }
    _price.text = quote.rate;
    _filledPrice = quote.rate;
  }

  void _pickSource(String key, MarketSnapshot snapshot, AppLanguage language) {
    setState(() {
      _priceKey = key.isEmpty ? null : key;
      if (_priceKey == null) return;
      final product = snapshot.gold[key];
      if (product != null && _name.text.trim().isEmpty) {
        _name.text = _productName(product, language);
      }
      _fillPrice();
    });
  }

  static String _productName(MarketGoldPrice product, AppLanguage language) =>
      language == AppLanguage.vi ? product.labelVi : product.labelEn;

  Future<void> _save(GoldType? existing, bool isPrivate) async {
    if (_busy) return;
    setState(() => _failure = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    final useCases = ref.read(goldTypeUseCasesProvider);
    if (useCases == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    setState(() => _busy = true);
    final quote = _quote();
    final market = quote == null
        ? null
        : (rate: quote.rate, at: quote.fetchedAt);
    final Result<GoldType, Failure> result;
    if (existing == null) {
      result = isPrivate
          ? await useCases.createPrivateType(
              label: _name.text,
              unit: _unit,
              priceText: _price.text,
              priceKey: _priceKey,
              market: market,
            )
          : await useCases.createHouseholdType(
              label: _name.text,
              unit: _unit,
              priceText: _price.text,
              priceKey: _priceKey,
              market: market,
            );
    } else {
      result = isPrivate
          ? await useCases.editPrivateType(
              existing,
              label: _name.text,
              priceText: _price.text,
              priceKey: _priceKey,
              manualOnly: _priceKey == null,
              market: market,
            )
          : await useCases.editHouseholdType(
              existing,
              label: _name.text,
              priceText: _price.text,
              priceKey: _priceKey,
              manualOnly: _priceKey == null,
              market: market,
            );
    }
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Ok(:final value):
        if (context.canPop()) {
          context.pop(value.code);
        }
      case Err(:final error):
        setState(() => _failure = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shared = ref.watch(householdGoldTypesProvider);
    final privateTypes = ref.watch(privateGoldTypesProvider);
    final existing = _typeOf(
      shared.value ?? const [],
      privateTypes.value ?? const [],
    );
    final isPrivate = existing == null
        ? widget.private
        : existing.visibility is PrivateGoldType;
    final title = switch ((_editing, isPrivate)) {
      (false, false) => l10n.goldTypeCreateTitle,
      (true, false) => l10n.goldTypeEditTitle,
      (false, true) => l10n.goldTypePrivateCreateTitle,
      (true, true) => l10n.goldTypePrivateEditTitle,
    };
    final Widget body;
    if (_editing && existing == null) {
      final loading = shared.isLoading || privateTypes.isLoading;
      body = Center(
        child: loading
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceLg),
                child: Text(
                  l10n.goldTypeUnavailable,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyLg.copyWith(
                    color: context.appColors.onSurfaceVariant,
                  ),
                ),
              ),
      );
    } else {
      if (!_loaded) {
        _loaded = true;
        if (existing != null) {
          _name.text = existing.label;
          _price.text = existing.fxToMain;
          _unit = existing.unit;
          _priceKey = existing.priceKey;
        }
      }
      body = WriteAccessGate(
        permission: isPrivate
            ? HouseholdPermission.manageOwnPrivateFunds
            : HouseholdPermission.manageAccountsAndCategories,
        builder: (context, canWrite) => _buildForm(
          context,
          existing: existing,
          isPrivate: isPrivate,
          canWrite: canWrite,
        ),
      );
    }
    return FullScreenPage(
      title: title,
      onClose: () {
        if (context.canPop()) context.pop();
      },
      child: body,
    );
  }

  Widget _buildForm(
    BuildContext context, {
    required GoldType? existing,
    required bool isPrivate,
    required bool canWrite,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final main = ref.watch(
      currentHouseholdProvider.select((state) => state.value?.mainCurrency),
    );
    final snapshot =
        ref.watch(marketSnapshotProvider).value ?? const MarketSnapshot();
    final products = snapshot.gold.values.toList()
      ..sort((a, b) => b.priceKey.compareTo(a.priceKey));
    final followed = _priceKey;
    // A price the snapshot no longer has stays listed while the type
    // follows it.
    final sources = [
      ('', l10n.goldTypePriceSourceManual),
      for (final product in products)
        (product.priceKey, _productName(product, language)),
      if (followed != null && !snapshot.gold.containsKey(followed))
        (followed, followed),
    ];
    final margin = windowClassOf(context).margin;
    final failure = _failure;
    final note = AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant);
    final fields = <Widget>[
      TextFormField(
        key: const ValueKey('gold-type-name'),
        controller: _name,
        enabled: !_busy,
        decoration: InputDecoration(labelText: l10n.goldTypeNameLabel),
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.next,
        inputFormatters: [LengthLimitingTextInputFormatter(maxGoldLabelLength)],
        validator: (value) {
          final trimmed = (value ?? '').trim();
          if (trimmed.isEmpty) return l10n.goldTypeNameEmpty;
          if (trimmed.runes.length > maxGoldLabelLength) {
            return l10n.goldTypeNameTooLong('$maxGoldLabelLength');
          }
          return null;
        },
        errorBuilder: fieldErrorBuilder,
      ),
      const SizedBox(height: AppSpacing.spaceMd),
      Semantics(
        container: true,
        label: l10n.goldTypeUnitLabel,
        child: Text(
          l10n.goldTypeUnitLabel,
          style: AppTypography.labelLg.copyWith(color: colors.onSurface),
        ),
      ),
      const SizedBox(height: AppSpacing.spaceXs),
      SegmentedControl<GoldUnit>(
        label: l10n.goldTypeUnitLabel,
        keyPrefix: 'gold-type-unit',
        values: GoldUnit.values,
        selected: _unit,
        labelOf: (unit) => goldUnitName(l10n, unit),
        onSelected: _editing || _busy
            ? null
            : (unit) => setState(() {
                _unit = unit;
                if (_filledPrice != null && _price.text == _filledPrice) {
                  _fillPrice();
                }
              }),
      ),
      if (_editing) ...[
        const SizedBox(height: AppSpacing.spaceXs),
        Text(
          l10n.goldTypeUnitLocked,
          key: const ValueKey('gold-type-unit-locked'),
          style: note,
        ),
      ],
      const SizedBox(height: AppSpacing.spaceMd),
      DropdownButtonFormField<String>(
        key: const ValueKey('gold-type-source'),
        icon: const Icon(Symbols.chevron_right_rounded),
        initialValue: _priceKey ?? '',
        isExpanded: true,
        decoration: InputDecoration(
          labelText: l10n.goldTypePriceSourceLabel,
          helperText: l10n.goldTypePriceSourceHelper,
          helperMaxLines: 4,
        ),
        items: [
          for (final (key, name) in sources)
            DropdownMenuItem(
              value: key,
              child: Text(
                name,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
              ),
            ),
        ],
        onChanged: _busy
            ? null
            : (key) => _pickSource(key ?? '', snapshot, language),
      ),
      const SizedBox(height: AppSpacing.spaceMd),
      TextFormField(
        key: const ValueKey('gold-type-price'),
        controller: _price,
        enabled: !_busy,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: l10n.goldTypePriceLabel(
            goldUnitSymbol(_unit, language),
            main == null ? '' : currencySymbolOf(main),
          ),
          helperText: l10n.goldTypePriceHelper,
          helperMaxLines: 3,
        ),
        validator: (value) => normalizeRateInput(value ?? '') == null
            ? l10n.goldTypePriceInvalid
            : null,
        errorBuilder: fieldErrorBuilder,
      ),
      if (_quote() case final quote?)
        ValueListenableBuilder(
          valueListenable: _price,
          builder: (context, value, _) =>
              normalizeRateInput(value.text) != quote.rate
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
                  child: PriceFreshnessLine(
                    key: const ValueKey('gold-type-price-freshness'),
                    source: RateSource.market,
                    at: quote.fetchedAt,
                    freshness: priceFreshness(
                      quote.fetchedAt,
                      ref.read(appClockProvider)(),
                    ),
                  ),
                ),
        ),
      if (isPrivate) ...[
        const SizedBox(height: AppSpacing.spaceMd),
        Text(
          l10n.goldTypePrivateNote,
          key: const ValueKey('gold-type-private-note'),
          style: note,
        ),
      ],
      if (failure != null) ...[
        const SizedBox(height: AppSpacing.spaceMd),
        Semantics(
          liveRegion: true,
          child: FieldError(message: failureMessage(l10n, failure)),
        ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: margin,
              vertical: AppSpacing.spaceMd,
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: mediumMaxContentWidth,
                ),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: fields,
                  ),
                ),
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: margin,
                vertical: AppSpacing.spaceSm,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: mediumMaxContentWidth,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const ValueKey('gold-type-save'),
                      onPressed: !canWrite || _busy
                          ? null
                          : () => unawaited(_save(existing, isPrivate)),
                      child: Text(l10n.commonSave),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
