import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_suggestions.dart';
import 'package:our_money/domain/events/event_use_cases.dart';
import 'package:our_money/domain/household/create_household.dart'
    show defaultMainCurrency;
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_error_message.dart';
import 'package:our_money/presentation/amount/amount_form_layout.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/danger_zone.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/events/event_labels.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// S50, the form of an event (Story 15.2): create one when [eventId] is
/// `null`, otherwise edit that event. A root route outside the navigation
/// shell ([FullScreenPage], ✕), laid out by [AmountFormLayout] with the
/// "Lưu" bar stuck to the bottom, behind a [WriteAccessGate] of
/// record_transactions.
///
/// The fields, in order: the kind (chips, "Loại khác…" with a typed name and
/// the kinds the household used before); the name; the first day and the
/// optional last day; the venue; the caterer and contacts; the budget in the
/// household's main currency (with the numeric keypad); the planned costs
/// (name, optional expense category, amount; at most 50); the notes. Editing
/// adds "Đánh dấu đã xong" / "Mở lại" and, last, the "Vùng nguy hiểm" with
/// "Xoá Đám tiệc", which asks first and says how many transactions stay.
///
/// "Lưu" works offline. It reports an empty name, an end before the start
/// and a wrong amount with a [FieldError] and writes nothing. Closing with
/// unsaved changes asks "Bỏ thay đổi?" first. An event that is gone shows
/// "Đám tiệc này không còn".
class EventFormScreen extends ConsumerStatefulWidget {
  /// Creates the form for a new event, or for event [eventId].
  const new({super.key, this.eventId});

  /// The event edited, or `null` to create one.
  final String? eventId;

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

/// One planned cost being edited.
class _ItemDraft {
  new({
    required this.id,
    String label = '',
    String amount = '',
    this.categoryId,
  }) : label = TextEditingController(text: label),
       amount = TextEditingController(text: amount);

  final String id;
  final TextEditingController label;
  final TextEditingController amount;
  String? categoryId;

  String get signature => '$id|${label.text}|${amount.text}|$categoryId';

  void dispose() {
    label.dispose();
    amount.dispose();
  }
}

/// The values of the form, compared to tell whether something changed.
typedef _Values = ({
  EventType type,
  String typeLabel,
  String name,
  CalendarDay startsOn,
  CalendarDay? endsOn,
  String venue,
  String vendor,
  String notes,
  String budget,
  String items,
  EventStatus status,
});

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  final TextEditingController _typeLabel = TextEditingController();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _venue = TextEditingController();
  final TextEditingController _vendor = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final FocusNode _budgetFocus = FocusNode(debugLabel: 'EventForm budget');
  final List<_ItemDraft> _items = [];
  AmountInputController? _budget;
  EventType _type = EventType.wedding;
  CalendarDay _startsOn = CalendarDay(1970, 1, 1);
  CalendarDay? _endsOn;
  EventStatus _status = EventStatus.planned;
  String _currency = defaultMainCurrency;
  List<String> _typeSuggestions = const [];
  bool _keypadOpen = false;
  bool _busy = false;
  bool _canWrite = false;
  bool _showErrors = false;
  bool _itemLimitHit = false;
  Failure? _failure;
  _Values? _initial;
  bool _closing = false;

  bool get _editing => widget.eventId != null;

  @override
  void initState() {
    super.initState();
    for (final controller in [_typeLabel, _name, _venue, _vendor, _notes]) {
      controller.addListener(_changed);
    }
    _budgetFocus.addListener(_budgetFocusChanged);
  }

  @override
  void dispose() {
    _typeLabel.dispose();
    _name.dispose();
    _venue.dispose();
    _vendor.dispose();
    _notes.dispose();
    _budgetFocus.dispose();
    _budget?.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _budgetFocusChanged() {
    // A keyboard user reaching the budget opens the keypad.
    if (_budgetFocus.hasFocus &&
        !_keypadOpen &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      setState(() => _keypadOpen = true);
    }
  }

  void _closeKeypad() {
    if (_keypadOpen) setState(() => _keypadOpen = false);
  }

  _Values get _values => (
    type: _type,
    typeLabel: _typeLabel.text,
    name: _name.text,
    startsOn: _startsOn,
    endsOn: _endsOn,
    venue: _venue.text,
    vendor: _vendor.text,
    notes: _notes.text,
    budget: _budget?.expression ?? '',
    items: _items.map((item) => item.signature).join('\n'),
    status: _status,
  );

  bool get _dirty => _initial != null && _values != _initial;

  /// Fills the form once: from [event] when editing, otherwise empty, from
  /// today.
  void _load(
    Event? event,
    LedgerSnapshot snapshot,
    CurrentHousehold household,
  ) {
    _typeSuggestions = eventTypeSuggestions(snapshot);
    _currency =
        event?.budget?.currency ??
        (event != null && event.budgetItems.isNotEmpty
            ? event.budgetItems.first.amount.currency
            : household.mainCurrency);
    if (event == null) {
      _startsOn = CalendarDay.localDateOf(ref.read(appClockProvider)());
    } else {
      _type = event.eventType;
      _typeLabel.text = event.eventTypeLabel ?? '';
      _name.text = event.name;
      _startsOn = event.startsOn;
      _endsOn = event.endsOn;
      _venue.text = event.venue;
      _vendor.text = event.vendorNotes;
      _notes.text = event.notes;
      _status = event.status;
      for (final item in event.budgetItems) {
        _items.add(
          _ItemDraft(
            id: item.id,
            label: item.label,
            amount: item.amount.minor == 0
                ? ''
                : formatMoneyNumber(item.amount, ref.read(appLanguageProvider)),
            categoryId: item.categoryId,
          ),
        );
      }
    }
    _budget = AmountInputController(
      currency: _currency,
      allowZero: true,
      initial: event?.budget,
    )..addListener(_changed);
    for (final item in _items) {
      item.label.addListener(_changed);
      item.amount.addListener(_changed);
    }
    _initial = _values;
  }

  Future<void> _close() async {
    if (_closing) return;
    if (_dirty) {
      final l10n = AppLocalizations.of(context);
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => ConfirmDialog(
          title: l10n.discardChangesTitle,
          body: l10n.discardChangesBody,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.discardChangesKeepEditing),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.discardChangesDiscard),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    _leave();
  }

  void _leave() {
    _closing = true;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.events);
    }
  }

  Future<void> _pickDay({required bool end}) async {
    final current = end ? (_endsOn ?? _startsOn) : _startsOn;
    final first = DateTime(2000);
    final last = DateTime(2100, 12, 31);
    var initial = DateTime(current.year, current.month, current.day);
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (!mounted || day == null) return;
    final picked = CalendarDay(day.year, day.month, day.day);
    setState(() {
      if (end) {
        _endsOn = picked;
      } else {
        _startsOn = picked;
      }
    });
  }

  void _addItem() {
    if (_items.length >= eventBudgetItemsMax) {
      setState(() => _itemLimitHit = true);
      return;
    }
    final item = _ItemDraft(id: newId())
      ..label.addListener(_changed)
      ..amount.addListener(_changed);
    setState(() => _items.add(item));
  }

  void _removeItem(_ItemDraft item) {
    setState(() {
      _items.remove(item);
      _itemLimitHit = false;
    });
    item.dispose();
  }

  Future<void> _pickItemCategory(
    _ItemDraft item,
    LedgerSnapshot snapshot,
    CurrentHousehold household,
  ) async {
    final router = GoRouter.of(context);
    final id = await showCategoryPicker(
      context,
      snapshot: snapshot,
      kind: CategoryKind.expense,
      subcategoriesEnabled: household.subcategoriesEnabled,
      canManage: household.can(HouseholdPermission.manageAccountsAndCategories),
      selectedId: item.categoryId,
      onOpenCategories: () =>
          unawaited(router.push<void>(AppRoutes.categories)),
    );
    if (!mounted || id == null) return;
    setState(() => item.categoryId = id);
  }

  /// The budget typed: the money, `null` for an empty field.
  Money? get _typedBudget => switch (_budget?.evaluation) {
    Ok(:final value) => value.money,
    _ => null,
  };

  /// Whether the budget field holds something that is not an amount.
  bool get _budgetInvalid {
    final budget = _budget;
    return budget != null &&
        budget.expression.isNotEmpty &&
        budget.evaluation.isErr;
  }

  /// The amount of [item]: 0 when empty, otherwise the parsed amount;
  /// `null` when it is not an amount (or negative).
  Result<Money, AmountInputError> _itemAmount(
    _ItemDraft item,
    AppLanguage language,
  ) {
    final text = item.amount.text;
    if (text.trim().isEmpty) return Ok(Money(0, _currency));
    return switch (parseMoneyInput(text, _currency, language)) {
      Ok(:final value) when value.minor < 0 => const Err(
        AmountInputError.invalid,
      ),
      final result => result,
    };
  }

  /// The error under the name field, or `null`.
  String? _nameError(AppLocalizations l10n) =>
      _showErrors && _name.text.trim().isEmpty
      ? l10n.eventsErrorNameEmpty
      : null;

  /// The error under the end date, or `null`.
  String? _endsError(AppLocalizations l10n) {
    final endsOn = _endsOn;
    return endsOn != null && endsOn.isBefore(_startsOn)
        ? l10n.eventsErrorEndsBeforeStart
        : null;
  }

  bool _formValid(AppLanguage language) =>
      _name.text.trim().isNotEmpty &&
      (_endsOn == null || !_endsOn!.isBefore(_startsOn)) &&
      !_budgetInvalid &&
      _items.every((item) => _itemAmount(item, language).isOk);

  EventDraft _draft(AppLanguage language) {
    final customType = _type == EventType.other;
    return EventDraft(
      eventType: _type,
      eventTypeLabel: customType ? _typeLabel.text : null,
      name: _name.text,
      startsOn: _startsOn,
      endsOn: _endsOn,
      venue: _venue.text,
      vendorNotes: _vendor.text,
      notes: _notes.text,
      budget: _typedBudget,
      budgetItems: [
        for (final item in _items)
          EventBudgetItem(
            id: item.id,
            label: item.label.text.trim(),
            amount: switch (_itemAmount(item, language)) {
              Ok(:final value) => value,
              Err() => Money(0, _currency),
            },
            categoryId: item.categoryId,
          ),
      ],
      status: _status,
    );
  }

  Future<void> _save() async {
    if (_busy || _closing || !_canWrite) return;
    final language = ref.read(appLanguageProvider);
    if (!_formValid(language)) {
      setState(() => _showErrors = true);
      return;
    }
    final useCases = ref.read(eventUseCasesProvider);
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (useCases == null || snapshot == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final draft = _draft(language);
    final id = widget.eventId;
    final Result<Object?, Failure> result = id == null
        ? await useCases.create(draft)
        : await useCases.update(snapshot: snapshot, id: id, draft: draft);
    if (!mounted) return;
    switch (result) {
      case Ok():
        _leave();
      case Err(:final error):
        setState(() {
          _busy = false;
          _failure = error;
        });
    }
  }

  Future<void> _delete() async {
    final id = widget.eventId;
    if (id == null || _busy || _closing || !_canWrite) return;
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final linked = ref.read(eventLinkedCountProvider(id));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.eventsDeleteTitle,
        body: l10n.eventsDeleteBody(linked),
        actions: [
          TextButton(
            key: const ValueKey('event-delete-cancel'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('event-delete-confirm'),
            style: TextButton.styleFrom(foregroundColor: colors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final useCases = ref.read(eventUseCasesProvider);
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (useCases == null || snapshot == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final result = await useCases.delete(snapshot: snapshot, id: id);
    if (!mounted) return;
    switch (result) {
      case Ok():
        _closing = true;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.eventsDeleted)));
        router.go(AppRoutes.events);
      case Err(:final error):
        setState(() {
          _busy = false;
          _failure = error;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(currentHouseholdProvider).value;
    final ledger = ref.watch(ledgerStateProvider).value;
    final language = ref.watch(appLanguageProvider);
    final id = widget.eventId;
    final event = id == null ? null : ledger?.snapshot.event(id);
    final title = _editing ? l10n.eventsFormEditTitle : l10n.eventsFormNewTitle;
    final Widget body;
    if (household == null || ledger == null || !ledger.loaded) {
      body = const Center(child: CircularProgressIndicator());
    } else if (id != null &&
        _initial == null &&
        (event == null || event.deletedAt != null)) {
      body = EmptyState(
        key: const ValueKey('event-form-gone'),
        icon: AppDestination.events.icon,
        title: l10n.eventsGoneTitle,
        body: l10n.eventsGoneBody,
        action: FilledButton(
          key: const ValueKey('event-form-gone-back'),
          onPressed: _leave,
          child: Text(l10n.eventsGoneBack),
        ),
      );
    } else {
      if (_initial == null) _load(event, ledger.snapshot, household);
      body = WriteAccessGate(
        permission: HouseholdPermission.recordTransactions,
        builder: (context, canWrite) {
          _canWrite = canWrite;
          return _buildForm(
            context,
            snapshot: ledger.snapshot,
            household: household,
            language: language,
            canWrite: canWrite,
          );
        },
      );
    }
    return PopScope(
      canPop: !_dirty || _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: FullScreenPage(
        title: title,
        onClose: () => unawaited(_close()),
        child: body,
      ),
    );
  }

  Widget _gap([double height = AppSpacing.spaceMd]) => SizedBox(height: height);

  Widget _buildForm(
    BuildContext context, {
    required LedgerSnapshot snapshot,
    required CurrentHousehold household,
    required AppLanguage language,
    required bool canWrite,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final enabled = !_busy;
    final budget = _budget!;
    final nameError = _nameError(l10n);
    final endsError = _endsError(l10n);
    final failure = _failure;
    const customTypes = [
      EventType.wedding,
      EventType.engagement,
      EventType.birthday,
      EventType.firstMonth,
      EventType.housewarming,
      EventType.funeral,
    ];

    Widget textField({
      required Key key,
      required TextEditingController controller,
      required String label,
      required int maxLength,
      int maxLines = 1,
      TextCapitalization capitalization = TextCapitalization.sentences,
    }) => TextField(
      key: key,
      controller: controller,
      enabled: enabled,
      onTap: _closeKeypad,
      inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
      minLines: 1,
      maxLines: maxLines,
      keyboardType: maxLines > 1 ? TextInputType.multiline : TextInputType.text,
      textCapitalization: capitalization,
      decoration: recordFieldDecoration(label),
    );

    final fields = FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: l10n.eventsFieldType,
            child: Wrap(
              key: const ValueKey('event-form-type'),
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceSm,
              children: [
                for (final type in customTypes)
                  ChoiceChip(
                    key: ValueKey('event-form-type-${type.wireName}'),
                    label: Text(eventTypeName(l10n, type)),
                    selected: _type == type,
                    onSelected: enabled
                        ? (_) => setState(() => _type = type)
                        : null,
                  ),
                ChoiceChip(
                  key: const ValueKey('event-form-type-other'),
                  label: Text(l10n.eventsTypeOtherChip),
                  selected: _type == EventType.other,
                  onSelected: enabled
                      ? (_) => setState(() => _type = EventType.other)
                      : null,
                ),
              ],
            ),
          ),
          if (_type == EventType.other) ...[
            _gap(AppSpacing.spaceSm),
            textField(
              key: const ValueKey('event-form-type-label'),
              controller: _typeLabel,
              label: l10n.eventsTypeLabelField,
              maxLength: eventTypeLabelMaxLength,
            ),
            if (_typeSuggestions.isNotEmpty) ...[
              _gap(AppSpacing.spaceSm),
              Wrap(
                spacing: AppSpacing.spaceSm,
                runSpacing: AppSpacing.spaceSm,
                children: [
                  for (final (index, label) in _typeSuggestions.indexed)
                    ActionChip(
                      key: ValueKey('event-form-type-suggestion-$index'),
                      label: Text(label),
                      onPressed: enabled ? () => _typeLabel.text = label : null,
                    ),
                ],
              ),
            ],
          ],
          _gap(),
          textField(
            key: const ValueKey('event-form-name'),
            controller: _name,
            label: l10n.eventsFieldName,
            maxLength: eventNameMaxLength,
          ),
          if (nameError != null) ...[
            _gap(AppSpacing.spaceXs),
            Semantics(
              liveRegion: true,
              child: FieldError(
                key: const ValueKey('event-form-name-error'),
                message: nameError,
              ),
            ),
          ],
          _gap(),
          RecordPickerField(
            key: const ValueKey('event-form-starts'),
            label: l10n.eventsFieldStartsOn,
            value: formatDay(
              _startsOn.year,
              _startsOn.month,
              _startsOn.day,
              language,
            ),
            placeholder: '',
            onTap: enabled ? () => unawaited(_pickDay(end: false)) : null,
          ),
          _gap(),
          RecordPickerField(
            key: const ValueKey('event-form-ends'),
            label: l10n.eventsFieldEndsOn,
            value: _endsOn == null
                ? null
                : formatDay(
                    _endsOn!.year,
                    _endsOn!.month,
                    _endsOn!.day,
                    language,
                  ),
            placeholder: l10n.eventsEndsOnNone,
            onTap: enabled ? () => unawaited(_pickDay(end: true)) : null,
          ),
          if (_endsOn != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const ValueKey('event-form-ends-clear'),
                onPressed: enabled
                    ? () => setState(() => _endsOn = null)
                    : null,
                child: Text(l10n.eventsEndsOnClear),
              ),
            ),
          if (endsError != null) ...[
            _gap(AppSpacing.spaceXs),
            Semantics(
              liveRegion: true,
              child: FieldError(
                key: const ValueKey('event-form-ends-error'),
                message: endsError,
              ),
            ),
          ],
          _gap(),
          textField(
            key: const ValueKey('event-form-venue'),
            controller: _venue,
            label: l10n.eventsFieldVenue,
            maxLength: eventVenueMaxLength,
          ),
          _gap(),
          textField(
            key: const ValueKey('event-form-vendor'),
            controller: _vendor,
            label: l10n.eventsFieldVendor,
            maxLength: eventNotesMaxLength,
            maxLines: 3,
          ),
          _gap(),
          AmountInput(
            key: const ValueKey('event-form-budget'),
            controller: budget,
            language: language,
            focusNode: _budgetFocus,
            label: l10n.eventsFieldBudget,
            onTap: () {
              if (!_keypadOpen) setState(() => _keypadOpen = true);
            },
            onSubmitted: () => unawaited(_save()),
          ),
          _gap(AppSpacing.spaceLg),
          Semantics(
            header: true,
            child: Text(
              l10n.eventsBudgetItemsTitle,
              style: AppTypography.groupTitle.copyWith(
                color: colors.groupTitle,
              ),
            ),
          ),
          for (final item in _items)
            _ItemEditor(
              key: ValueKey('event-form-item-${item.id}'),
              item: item,
              enabled: enabled,
              currency: _currency,
              language: language,
              categoryName: item.categoryId == null
                  ? null
                  : categoryLabel(
                      snapshot,
                      item.categoryId!,
                      deletedSuffix: l10n.categoryDeletedSuffix,
                    ),
              onTap: _closeKeypad,
              onRemove: () => _removeItem(item),
              onPickCategory: () =>
                  unawaited(_pickItemCategory(item, snapshot, household)),
            ),
          if (_itemLimitHit && _items.length >= eventBudgetItemsMax) ...[
            _gap(AppSpacing.spaceXs),
            Semantics(
              liveRegion: true,
              child: FieldError(
                key: const ValueKey('event-form-items-error'),
                message: l10n.eventsErrorTooManyItems,
              ),
            ),
          ],
          _gap(AppSpacing.spaceSm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TonalButton.icon(
              key: const ValueKey('event-form-add-item'),
              onPressed: enabled ? _addItem : null,
              icon: const Icon(Symbols.add_rounded),
              label: Text(l10n.eventsBudgetItemAdd),
            ),
          ),
          _gap(),
          textField(
            key: const ValueKey('event-form-notes'),
            controller: _notes,
            label: l10n.eventsFieldNotes,
            maxLength: eventNotesMaxLength,
            maxLines: 3,
          ),
          if (_editing) ...[
            _gap(AppSpacing.spaceLg),
            Text(
              _status == EventStatus.done
                  ? l10n.eventsStatusDone
                  : l10n.eventsStatusPlanned,
              key: const ValueKey('event-form-status-line'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            _gap(AppSpacing.spaceSm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TonalButton(
                key: const ValueKey('event-form-status'),
                onPressed: enabled
                    ? () => setState(
                        () => _status = _status == EventStatus.done
                            ? EventStatus.planned
                            : EventStatus.done,
                      )
                    : null,
                child: Text(
                  _status == EventStatus.done
                      ? l10n.eventsReopen
                      : l10n.eventsMarkDone,
                ),
              ),
            ),
            if (canWrite) ...[
              _gap(GroupedListTokens.dangerZoneGap),
              DangerZone(
                actions: [
                  DangerZoneAction(
                    title: l10n.eventsDelete,
                    description: l10n.eventsDeleteConsequence,
                    buttonLabel: l10n.eventsDelete,
                    icon: const Icon(Symbols.delete_rounded),
                    buttonKey: const ValueKey('event-form-delete'),
                    onPressed: enabled ? () => unawaited(_delete()) : null,
                  ),
                ],
              ),
            ],
          ],
          if (failure != null) ...[
            _gap(),
            Semantics(
              liveRegion: true,
              child: FieldError(
                key: const ValueKey('event-form-failure'),
                message: failureMessage(l10n, failure),
              ),
            ),
          ],
        ],
      ),
    );

    final saveButton = FilledButton(
      key: const ValueKey('event-form-save'),
      onPressed: canWrite && enabled ? () => unawaited(_save()) : null,
      child: Text(l10n.commonSave, textAlign: TextAlign.center),
    );

    return AmountFormLayout(
      fields: fields,
      saveButton: saveButton,
      keypad: _keypadOpen
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.spaceSm,
                    ),
                    child: TextButton.icon(
                      key: const ValueKey('event-form-hide-keypad'),
                      onPressed: () => setState(() => _keypadOpen = false),
                      icon: const Icon(Symbols.keyboard_hide_rounded),
                      label: Text(l10n.recordHideKeypad),
                    ),
                  ),
                ),
                AmountKeypad(controller: budget, language: language),
              ],
            )
          : null,
    );
  }
}

/// One planned cost of the form: its name with a remove button, the optional
/// expense category and the amount (a plain field read by
/// [parseMoneyInput]), with the error of the amount under it.
class _ItemEditor extends StatelessWidget {
  const new({
    super.key,
    required this.item,
    required this.enabled,
    required this.currency,
    required this.language,
    required this.categoryName,
    required this.onTap,
    required this.onRemove,
    required this.onPickCategory,
  });

  final _ItemDraft item;
  final bool enabled;
  final String currency;
  final AppLanguage language;
  final String? categoryName;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final VoidCallback onPickCategory;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final text = item.amount.text;
    final parsed = text.trim().isEmpty
        ? null
        : parseMoneyInput(text, currency, language);
    final error = switch (parsed) {
      Err(:final error) => amountErrorMessage(l10n, error),
      Ok(:final value) when value.minor < 0 => l10n.accountFormAmountInvalid,
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceSm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      key: ValueKey('event-form-item-label-${item.id}'),
                      controller: item.label,
                      enabled: enabled,
                      onTap: onTap,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                          eventBudgetItemLabelMaxLength,
                        ),
                      ],
                      textCapitalization: TextCapitalization.sentences,
                      decoration: recordFieldDecoration(
                        l10n.eventsBudgetItemLabel,
                      ),
                    ),
                  ),
                  IconButton(
                    key: ValueKey('event-form-item-remove-${item.id}'),
                    tooltip: l10n.eventsBudgetItemRemove,
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    onPressed: enabled ? onRemove : null,
                    icon: const Icon(Symbols.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              RecordPickerField(
                key: ValueKey('event-form-item-category-${item.id}'),
                label: l10n.eventsBudgetItemCategory,
                value: categoryName,
                placeholder: '',
                onTap: enabled ? onPickCategory : null,
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              TextField(
                key: ValueKey('event-form-item-amount-${item.id}'),
                controller: item.amount,
                enabled: enabled,
                onTap: onTap,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
                  LengthLimitingTextInputFormatter(24),
                ],
                decoration: InputDecoration(
                  labelText: l10n.eventsBudgetItemAmount,
                  suffixText: currencySymbolOf(currency),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: AppSpacing.spaceXs),
                Semantics(
                  liveRegion: true,
                  child: FieldError(
                    key: ValueKey('event-form-item-error-${item.id}'),
                    message: error,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
