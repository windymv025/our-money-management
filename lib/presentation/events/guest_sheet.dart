import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/event_suggestions.dart';
import 'package:our_money/domain/events/guest_list.dart';
import 'package:our_money/domain/events/guest_use_cases.dart';
import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/events/guest_labels.dart';
import 'package:our_money/presentation/gold/quantity_input.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Opens S51, the guest sheet of event [eventId]: for a new guest, or for
/// [guest] to change. A new guest also gets "Lưu và thêm tiếp" (quick add).
Future<void> showGuestSheet(
  BuildContext context, {
  required String eventId,
  EventGuest? guest,
}) => showAppModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => GuestSheet(eventId: eventId, guest: guest),
);

/// S51 (Story 15.4): name, relation (chips: the fixed ones for the kind of
/// event, those the household used, and "Khác…"), gift money (with a `000`
/// key, may be 0), people with them, attendance, how the gift came (tap the
/// chosen one again to clear it), an in-kind gift (a note only) and a note.
///
/// "Lưu" writes the guest through [EventGuestUseCases] (offline too) and
/// closes. "Lưu và thêm tiếp" (new guests only) writes it, keeps the sheet
/// open with the relation kept and every other field cleared, puts the focus
/// back on the name and announces "Đã thêm `<tên>`". A name of another event's
/// guest is suggested with what they gave; the same name in this event only
/// warns.
class GuestSheet extends ConsumerStatefulWidget {
  /// Creates the sheet for event [eventId], editing [guest] when given.
  const new({super.key, required this.eventId, this.guest});

  /// The event the guest belongs to.
  final String eventId;

  /// The guest to change, or `null` for a new one.
  final EventGuest? guest;

  @override
  ConsumerState<GuestSheet> createState() => _GuestSheetState();
}

class _GuestSheetState extends ConsumerState<GuestSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _gift = TextEditingController();
  final TextEditingController _otherRelation = TextEditingController();
  final TextEditingController _goldQuantity = TextEditingController();
  final TextEditingController _inKind = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final FocusNode _nameFocus = FocusNode();

  String _relation = '';
  bool _otherRelationMode = false;
  int _companions = 0;
  GuestAttendance _attendance = GuestAttendance.unknown;
  GiftVia? _via;
  String? _goldCode;
  bool _showErrors = false;
  bool _busy = false;
  bool _duplicate = false;
  List<GuestNameSuggestion> _suggestions = const [];
  Failure? _failure;
  bool _loaded = false;
  late String _currency;
  late GuestAttendance _defaultAttendance;

  bool get _editing => widget.guest != null;

  @override
  void initState() {
    super.initState();
    _name.addListener(_nameChanged);
  }

  @override
  void dispose() {
    _name.dispose();
    _gift.dispose();
    _otherRelation.dispose();
    _goldQuantity.dispose();
    _inKind.dispose();
    _note.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _load(Event event) {
    _loaded = true;
    final guest = widget.guest;
    _currency =
        guest?.gift.currency ??
        ref.read(currentHouseholdProvider).value?.mainCurrency ??
        'VND';
    _defaultAttendance = defaultGuestAttendance(
      event,
      ref.read(appTodayProvider),
    );
    if (guest == null) {
      _attendance = _defaultAttendance;
      return;
    }
    // Filling the form is not typing: the name listener stays out of it.
    _name.removeListener(_nameChanged);
    _name.text = guest.name;
    _name.addListener(_nameChanged);
    _relation = guest.relation;
    _gift.text = guest.gift.minor == 0
        ? ''
        : formatMoneyNumber(guest.gift, ref.read(appLanguageProvider));
    _companions = guest.companions;
    _attendance = guest.attendance;
    _via = guest.giftVia;
    final gold = guest.giftGold;
    if (gold != null) {
      _goldCode = gold.currency;
      _goldQuantity.text = goldQuantityText(
        gold,
        ref.read(appLanguageProvider),
      );
    }
    _inKind.text = guest.giftInKind ?? '';
    _note.text = guest.note;
  }

  void _nameChanged() {
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (snapshot == null) return;
    final name = _name.text;
    final suggestions = _editing
        ? const <GuestNameSuggestion>[]
        : guestNameSuggestions(snapshot, name, exceptEventId: widget.eventId);
    final duplicate = hasGuestNamed(
      snapshot,
      widget.eventId,
      name,
      exceptId: widget.guest?.id,
    );
    if (!mounted) return;
    setState(() {
      _suggestions = suggestions;
      _duplicate = duplicate;
    });
  }

  Result<Money, AmountInputError> _giftAmount(AppLanguage language) {
    final text = _gift.text;
    if (text.trim().isEmpty) return Ok(Money(0, _currency));
    return switch (parseMoneyInput(text, _currency, language)) {
      Ok(:final value) when value.minor < 0 => const Err(
        AmountInputError.invalid,
      ),
      final result => result,
    };
  }

  /// The gold of the form: `null` with no quantity (clearing the quantity
  /// clears the gold), an error for a quantity that is not above zero in the
  /// unit of the chosen type, or one with no type.
  Result<Money?, AmountInputError> _giftGold(AppLanguage language) {
    final code = _goldCode;
    if (_goldQuantity.text.trim().isEmpty) return const Ok(null);
    if (code == null) return const Err(AmountInputError.invalid);
    return switch (parseGoldQuantity(_goldQuantity.text, code, language)) {
      Ok(:final value) when value.minor > 0 => Ok(value),
      Ok() => const Err(AmountInputError.invalid),
      Err(:final error) => Err(error),
    };
  }

  String? _goldError(AppLocalizations l10n, AppLanguage language) {
    if (!_showErrors) return null;
    final code = _goldCode;
    return switch (_giftGold(language)) {
      Ok() => null,
      Err() when code == null => l10n.eventsGuestGoldNeedsType,
      Err(:final error) => goldQuantityErrorMessage(l10n, error, code!),
    };
  }

  String? _nameError(AppLocalizations l10n) {
    if (!_showErrors) return null;
    final name = _name.text.trim();
    if (name.isEmpty) return l10n.eventsGuestErrorNameEmpty;
    if (name.length > eventGuestNameMaxLength) {
      return l10n.eventsGuestErrorNameLong;
    }
    return null;
  }

  String? _giftError(AppLocalizations l10n, AppLanguage language) {
    if (_gift.text.trim().isEmpty) return null;
    return switch (_giftAmount(language)) {
      Err() => l10n.eventsGuestErrorGift,
      Ok() => null,
    };
  }

  void _appendThousand() {
    final text = _gift.text.trimRight();
    if (text.isEmpty) return;
    _gift.value = TextEditingValue(
      text: '${text}000',
      selection: TextSelection.collapsed(offset: text.length + 3),
    );
  }

  Future<void> _save({required bool next}) async {
    if (_busy) return;
    final language = ref.read(appLanguageProvider);
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    final gift = _giftAmount(language);
    final gold = _giftGold(language);
    if (name.isEmpty ||
        name.length > eventGuestNameMaxLength ||
        gift.isErr ||
        gold.isErr) {
      setState(() => _showErrors = true);
      return;
    }
    final useCases = ref.read(eventGuestUseCasesProvider);
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (useCases == null || snapshot == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    final relation = _otherRelationMode
        ? _otherRelation.text.trim()
        : _relation.trim();
    final draft = GuestDraft(
      name: name,
      gift: switch (gift) {
        Ok(:final value) => value,
        Err() => Money(0, _currency),
      },
      relation: relation,
      companions: _companions,
      attendance: _attendance,
      giftVia: _via,
      giftGold: switch (gold) {
        Ok(:final value) => value,
        Err() => null,
      },
      giftInKind: _inKind.text,
      note: _note.text,
    );
    setState(() {
      _busy = true;
      _failure = null;
    });
    final existing = widget.guest;
    final Result<Object?, Failure> result = existing == null
        ? await useCases.create(
            snapshot: snapshot,
            eventId: widget.eventId,
            draft: draft,
          )
        : await useCases.update(
            snapshot: snapshot,
            id: existing.id,
            draft: draft,
          );
    if (!mounted) return;
    switch (result) {
      case Err(:final error):
        setState(() {
          _busy = false;
          _failure = error;
        });
      case Ok():
        if (!next) {
          Navigator.of(context).pop();
          return;
        }
        _resetForNext();
        unawaited(
          SemanticsService.sendAnnouncement(
            View.of(context),
            l10n.eventsGuestAdded(name),
            Directionality.of(context),
          ),
        );
    }
  }

  /// Quick add: every field cleared but the relation, focus on the name.
  void _resetForNext() {
    _name.clear();
    _gift.clear();
    // Quick add keeps the gold type and clears the quantity.
    _goldQuantity.clear();
    _inKind.clear();
    _note.clear();
    setState(() {
      _busy = false;
      _showErrors = false;
      _companions = 0;
      _attendance = _defaultAttendance;
      _via = null;
      _suggestions = const [];
      _duplicate = false;
    });
    _nameFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final event = ref.watch(eventProvider(widget.eventId));
    if (event == null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceLg),
        child: Text(
          l10n.eventsGoneTitle,
          key: const ValueKey('guest-sheet-gone'),
          style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
        ),
      );
    }
    if (!_loaded) _load(event);
    final canWrite = ref.watch(canWriteEventsProvider);
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    final fixed = [
      for (final relation in fixedRelationsFor(event.eventType))
        fixedRelationLabel(l10n, relation),
    ];
    final chips = snapshot == null
        ? fixed
        : guestRelationSuggestions(snapshot, fixed: fixed);
    final selected = _relation.trim().toLowerCase();
    final nameError = _nameError(l10n);
    final giftError = _giftError(l10n, language);
    final goldTypes =
        ref.watch(householdGoldTypesProvider).value ?? const <GoldType>[];
    final goldError = _goldError(l10n, language);
    final inKindLength = _inKind.text.length;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        key: const ValueKey('guest-sheet'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.spaceMd,
          0,
          AppSpacing.spaceMd,
          AppSpacing.spaceLg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
                child: Text(
                  _editing
                      ? l10n.eventsGuestSheetEdit
                      : l10n.eventsGuestSheetNew,
                  style: AppTypography.headlineSm.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
            TextField(
              key: const ValueKey('guest-name'),
              controller: _name,
              focusNode: _nameFocus,
              autofocus: !_editing,
              enabled: !_busy,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: recordFieldDecoration(l10n.eventsGuestFieldName),
            ),
            if (nameError != null)
              _error('guest-name-error', nameError)
            else if (_duplicate)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.eventsGuestDuplicate,
                    key: const ValueKey('guest-duplicate'),
                    style: AppTypography.bodySm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            for (final suggestion in _suggestions)
              _SuggestionTile(
                suggestion: suggestion,
                language: language,
                onTap: () {
                  _name.text = suggestion.name;
                  _name.selection = TextSelection.collapsed(
                    offset: suggestion.name.length,
                  );
                  setState(() {
                    _otherRelationMode = false;
                    _relation = suggestion.relation;
                  });
                },
              ),
            const SizedBox(height: AppSpacing.spaceMd),
            Text(
              l10n.eventsGuestFieldRelation,
              style: AppTypography.labelLg.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceXs,
              children: [
                for (final chip in chips)
                  ChoiceChip(
                    key: ValueKey('guest-relation-$chip'),
                    label: Text(chip),
                    selected:
                        !_otherRelationMode && selected == chip.toLowerCase(),
                    onSelected: _busy
                        ? null
                        : (on) => setState(() {
                            _otherRelationMode = false;
                            _relation = on ? chip : '';
                          }),
                  ),
                ChoiceChip(
                  key: const ValueKey('guest-relation-other'),
                  label: Text(l10n.eventsGuestRelationOther),
                  selected: _otherRelationMode,
                  onSelected: _busy
                      ? null
                      : (on) => setState(() {
                          _otherRelationMode = on;
                          if (on) _relation = '';
                        }),
                ),
              ],
            ),
            if (_otherRelationMode) ...[
              const SizedBox(height: AppSpacing.spaceSm),
              TextField(
                key: const ValueKey('guest-relation-text'),
                controller: _otherRelation,
                enabled: !_busy,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(eventGuestRelationMaxLength),
                ],
                textCapitalization: TextCapitalization.sentences,
                decoration: recordFieldDecoration(
                  l10n.eventsGuestRelationOtherField,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.spaceMd),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('guest-gift'),
                    controller: _gift,
                    enabled: !_busy,
                    onChanged: (_) => setState(() {}),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
                      LengthLimitingTextInputFormatter(24),
                    ],
                    decoration: InputDecoration(
                      labelText: l10n.eventsGuestFieldGift,
                      suffixText: currencySymbolOf(_currency),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                TonalButton(
                  key: const ValueKey('guest-gift-thousand'),
                  onPressed: _busy ? null : _appendThousand,
                  child: Text(l10n.eventsGuestGiftThousand),
                ),
              ],
            ),
            if (giftError != null) _error('guest-gift-error', giftError),
            if (goldTypes.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              _GoldField(
                types: goldTypes,
                selected: _goldCode,
                controller: _goldQuantity,
                language: language,
                enabled: !_busy,
                error: goldError,
                onType: (code) => setState(() {
                  _goldCode = code;
                  // No type, no quantity: clearing the type clears the gold.
                  if (code == null) _goldQuantity.clear();
                }),
                onQuantity: () => setState(() {}),
              ),
            ],
            const SizedBox(height: AppSpacing.spaceMd),
            _CompanionsStepper(
              count: _companions,
              enabled: !_busy,
              onChanged: (value) => setState(() => _companions = value),
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            SegmentedControl<GuestAttendance>(
              label: l10n.eventsGuestFieldAttendance,
              keyPrefix: 'guest-attendance',
              values: GuestAttendance.values,
              selected: _attendance,
              labelOf: (value) => guestAttendanceLabel(l10n, value),
              onSelected: _busy
                  ? null
                  : (value) => setState(() => _attendance = value),
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            SegmentedControl<GiftVia?>(
              label: l10n.eventsGuestFieldVia,
              keyPrefix: 'guest-via',
              values: const [GiftVia.cash, GiftVia.transfer],
              selected: _via,
              notifyReselect: true,
              labelOf: (value) => giftViaLabel(l10n, value!),
              keyOf: (value) => value!.name,
              onSelected: _busy
                  ? null
                  : (value) =>
                        setState(() => _via = value == _via ? null : value),
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            TextField(
              key: const ValueKey('guest-in-kind'),
              controller: _inKind,
              enabled: !_busy,
              onChanged: (_) => setState(() {}),
              inputFormatters: [
                LengthLimitingTextInputFormatter(eventGuestGiftInKindMaxLength),
              ],
              decoration: recordFieldDecoration(l10n.eventsGuestFieldInKind)
                  .copyWith(
                    helperText: l10n.eventsGuestInKindCaption,
                    counterText: inKindLength == 0
                        ? null
                        : '$inKindLength/$eventGuestGiftInKindMaxLength',
                  ),
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            TextField(
              key: const ValueKey('guest-note'),
              controller: _note,
              enabled: !_busy,
              maxLines: 3,
              minLines: 1,
              inputFormatters: [
                LengthLimitingTextInputFormatter(eventGuestNoteMaxLength),
              ],
              textCapitalization: TextCapitalization.sentences,
              decoration: recordFieldDecoration(l10n.eventsGuestFieldNote),
            ),
            if (_failure != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
                child: Semantics(
                  liveRegion: true,
                  child: FieldError(
                    key: const ValueKey('guest-failure'),
                    message: failureMessage(l10n, _failure!),
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.spaceLg),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceSm,
              children: [
                if (!_editing)
                  TonalButton(
                    key: const ValueKey('guest-save-next'),
                    onPressed: _busy || !canWrite
                        ? null
                        : () => unawaited(_save(next: true)),
                    child: Text(l10n.eventsGuestSaveAndNext),
                  ),
                FilledButton(
                  key: const ValueKey('guest-save'),
                  onPressed: _busy || !canWrite
                      ? null
                      : () => unawaited(_save(next: false)),
                  child: Text(l10n.eventsGuestSave),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _error(String key, String message) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
    child: Semantics(
      liveRegion: true,
      child: FieldError(key: ValueKey(key), message: message),
    ),
  );
}

/// "Mừng vàng": the Household gold types as chips (tap the chosen one again
/// to clear it) and, once one is chosen, the quantity in its unit
/// (`quantity-input`).
class _GoldField extends StatelessWidget {
  const new({
    required this.types,
    required this.selected,
    required this.controller,
    required this.language,
    required this.enabled,
    required this.error,
    required this.onType,
    required this.onQuantity,
  });

  final List<GoldType> types;
  final String? selected;
  final TextEditingController controller;
  final AppLanguage language;
  final bool enabled;
  final String? error;
  final ValueChanged<String?> onType;
  final VoidCallback onQuantity;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final code = selected;
    return Column(
      key: const ValueKey('guest-gold'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.eventsGuestFieldGold,
            style: AppTypography.labelLg.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceXs,
          children: [
            for (final type in types)
              ChoiceChip(
                key: ValueKey('guest-gold-type-${type.code}'),
                label: Text(type.label),
                selected: code == type.code,
                onSelected: enabled
                    ? (on) => onType(on ? type.code : null)
                    : null,
              ),
          ],
        ),
        if (code != null) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          QuantityInput(
            key: const ValueKey('guest-gold-quantity'),
            controller: controller,
            goldCode: code,
            language: language,
            label: l10n.eventsGuestGoldQuantity,
            enabled: enabled,
            onChanged: (_) => onQuantity(),
          ),
        ],
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: Semantics(
              liveRegion: true,
              child: FieldError(
                key: const ValueKey('guest-gold-error'),
                message: error!,
              ),
            ),
          ),
      ],
    );
  }
}

/// A guest of another event offered under the name field: "Name · đã mừng
/// 500.000 ₫ ở Cưới Hà". A tap fills the name and the relation.
class _SuggestionTile extends StatelessWidget {
  const new({
    required this.suggestion,
    required this.language,
    required this.onTap,
  });

  final GuestNameSuggestion suggestion;
  final AppLanguage language;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final text = l10n.eventsGuestSuggestion(
      suggestion.name,
      formatMoney(suggestion.gift, language),
      suggestion.eventName,
    );
    return Semantics(
      button: true,
      label: text,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: ValueKey('guest-suggestion-${suggestion.name}'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Row(
            children: [
              Icon(Symbols.history_rounded, color: colors.onSurfaceVariant),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: Text(
                  text,
                  style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "− 0 +" stepper of the people who come with a guest (0 to 99).
class _CompanionsStepper extends StatelessWidget {
  const new({
    required this.count,
    required this.enabled,
    required this.onChanged,
  });

  final int count;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const size = BoxConstraints(
      minWidth: AppSpacing.minTouchTarget,
      minHeight: AppSpacing.minTouchTarget,
    );
    return Semantics(
      container: true,
      label: '${l10n.eventsGuestFieldCompanions}, $count',
      child: Row(
        children: [
          Expanded(
            child: ExcludeSemantics(
              child: Text(
                l10n.eventsGuestFieldCompanions,
                style: AppTypography.labelLg.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('guest-companions-less'),
            tooltip: l10n.eventsGuestCompanionsLess,
            constraints: size,
            onPressed: enabled && count > 0 ? () => onChanged(count - 1) : null,
            icon: const Icon(Symbols.remove_rounded),
          ),
          SizedBox(
            width: 32,
            child: Text(
              '$count',
              key: const ValueKey('guest-companions'),
              textAlign: TextAlign.center,
              style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
            ),
          ),
          IconButton(
            key: const ValueKey('guest-companions-more'),
            tooltip: l10n.eventsGuestCompanionsMore,
            constraints: size,
            onPressed: enabled && count < eventGuestCompanionsMax
                ? () => onChanged(count + 1)
                : null,
            icon: const Icon(Symbols.add_rounded),
          ),
        ],
      ),
    );
  }
}
