import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/day_notes/day_note_colors.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Size of one colour circle of S15; the touch target around it is
/// [AppSpacing.minTouchTarget].
const double dayNoteSwatchSize = 32;

/// S15, the form of a day note (Story 11.3): a full-screen child page, a
/// root route outside the navigation shell (a back arrow, no bottom bar), for
/// a new note ([noteId] `null`, starting on [date] or today) or an existing
/// one ([noteId]).
///
/// The fields: the day (a date picker), the text (up to [dayNoteMaxLength]
/// characters) and a row of the six note colours, each circle read by its
/// colour name, plus "Không màu" (the default). "Lưu" writes on the device
/// (offline too) and goes back; a blank text is not saved and says so under
/// the field. A note that exists also has "Xoá", after a confirmation (a soft
/// delete); a failed write keeps the form open with the general message.
/// Behind a [WriteAccessGate] of recording transactions: a member who lost
/// that right keeps the form but cannot save. Closing with unsaved changes
/// asks "Bỏ thay đổi?" first.
class DayNoteFormScreen extends ConsumerStatefulWidget {
  /// Creates the form.
  const new({super.key, this.noteId, this.date});

  /// The note to change, or `null` for a new one.
  final String? noteId;

  /// The day a new note starts on; today when `null`.
  final CalendarDay? date;

  @override
  ConsumerState<DayNoteFormScreen> createState() => _DayNoteFormScreenState();
}

class _DayNoteFormScreenState extends ConsumerState<DayNoteFormScreen> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _textFocus = FocusNode(debugLabel: 'DayNoteForm text');
  late CalendarDay _day;
  String? _color;
  DayNote? _initial;
  bool _loaded = false;
  bool _busy = false;
  bool _closing = false;
  bool _canWrite = false;
  String? _textError;
  Failure? _failure;

  @override
  void dispose() {
    _text.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  bool get _isNew => widget.noteId == null;

  bool get _dirty {
    if (!_loaded) return false;
    final initial = _initial;
    if (initial == null) {
      return _text.text.trim().isNotEmpty || _color != null;
    }
    return _text.text != initial.text ||
        _color != initial.color ||
        _day.iso != initial.occurredOn;
  }

  void _load(DayNote? note) {
    _loaded = true;
    _initial = note;
    if (note == null) {
      _day = widget.date ?? ref.read(appTodayProvider);
      return;
    }
    _day = CalendarDay.tryParse(note.occurredOn) ?? ref.read(appTodayProvider);
    _text.text = note.text;
    _color = note.color;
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
      context.go(AppRoutes.book);
    }
  }

  Future<void> _pickDay() async {
    final current = DateTime(_day.year, _day.month, _day.day);
    final earliest = DateTime(2000);
    final latest = DateTime(2100, 12, 31);
    // A note imported from a file may lie outside the usual range; the
    // picker asserts when the initial date is outside it.
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: current.isBefore(earliest) ? current : earliest,
      lastDate: current.isAfter(latest) ? current : latest,
    );
    if (!mounted || picked == null) return;
    setState(() => _day = CalendarDay(picked.year, picked.month, picked.day));
  }

  Future<void> _save() async {
    if (_busy || _closing || !_canWrite) return;
    final l10n = AppLocalizations.of(context);
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _textError = l10n.dayNoteTextRequired);
      _textFocus.requestFocus();
      return;
    }
    if (text.length > dayNoteMaxLength) {
      setState(() => _textError = l10n.dayNoteTextTooLong(dayNoteMaxLength));
      _textFocus.requestFocus();
      return;
    }
    final useCases = ref.read(dayNoteUseCasesProvider);
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (useCases == null || snapshot == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
      _textError = null;
    });
    final Result<void, Failure> result;
    final id = widget.noteId;
    if (id == null) {
      result = await useCases.create(
        occurredOn: _day.iso,
        text: text,
        color: _color,
      );
    } else {
      result = await useCases.update(
        snapshot: snapshot,
        id: id,
        occurredOn: _day.iso,
        text: text,
        color: _color,
      );
    }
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
    final id = widget.noteId;
    if (_busy || _closing || !_canWrite || id == null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.dayNoteDeleteTitle,
        body: l10n.dayNoteDeleteBody,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('day-note-delete-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final useCases = ref.read(dayNoteUseCasesProvider);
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
        _leave();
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
    final Widget body;
    if (household == null || ledger == null || !ledger.loaded) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      if (!_loaded && !_closing) {
        final note = widget.noteId == null
            ? null
            : ledger.snapshot.dayNote(widget.noteId!);
        if (widget.noteId == null || (note != null && note.deletedAt == null)) {
          _load(note);
        }
      }
      if (!_loaded) {
        body = EmptyState(
          key: const ValueKey('day-note-form-gone'),
          icon: AppDestination.book.icon,
          title: l10n.dayNoteGoneTitle,
          body: l10n.dayNoteGoneBody,
        );
      } else {
        body = WriteAccessGate(
          permission: HouseholdPermission.recordTransactions,
          builder: (context, canWrite) {
            _canWrite = canWrite;
            return _buildForm(context, canWrite: canWrite);
          },
        );
      }
    }
    return PopScope(
      canPop: !_dirty || _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: Scaffold(
        appBar: AppTopBar(
          title: _isNew ? l10n.dayNoteFormTitleNew : l10n.dayNoteFormTitleEdit,
          leading: AppTopBarLeading.back,
          onLeadingPressed: () => unawaited(_close()),
        ),
        body: body,
      ),
    );
  }

  Widget _buildForm(BuildContext context, {required bool canWrite}) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final colors = context.appColors;
    final enabled = canWrite && !_busy;
    final failure = _failure;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RecordPickerField(
              key: const ValueKey('day-note-day'),
              label: l10n.dayNoteDateLabel,
              value: formatDay(_day.year, _day.month, _day.day, language),
              placeholder: '',
              onTap: enabled ? () => unawaited(_pickDay()) : null,
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            TextField(
              key: const ValueKey('day-note-text'),
              controller: _text,
              focusNode: _textFocus,
              enabled: enabled,
              minLines: 3,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: recordFieldDecoration(
                l10n.dayNoteTextLabel,
                alwaysFloating: true,
              ).copyWith(errorText: _textError),
              onChanged: (_) => setState(() => _textError = null),
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            Text(
              l10n.dayNoteColorLabel,
              style: AppTypography.labelLg.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Semantics(
              container: true,
              explicitChildNodes: true,
              child: Wrap(
                key: const ValueKey('day-note-colors'),
                spacing: AppSpacing.spaceXs,
                runSpacing: AppSpacing.spaceXs,
                children: [
                  _Swatch(
                    colorKey: null,
                    selected: _color == null,
                    onTap: enabled ? () => setState(() => _color = null) : null,
                  ),
                  for (final key in dayNoteColorKeys)
                    _Swatch(
                      colorKey: key,
                      selected: _color == key,
                      onTap: enabled
                          ? () => setState(() => _color = key)
                          : null,
                    ),
                ],
              ),
            ),
            if (failure != null) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              Semantics(
                liveRegion: true,
                child: FieldError(
                  key: const ValueKey('day-note-failure'),
                  message: failureMessage(l10n, failure),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.spaceLg),
            FilledButton(
              key: const ValueKey('day-note-save'),
              onPressed: enabled ? () => unawaited(_save()) : null,
              child: Text(l10n.commonSave),
            ),
            if (!_isNew) ...[
              const SizedBox(height: AppSpacing.spaceSm),
              OutlinedButton(
                key: const ValueKey('day-note-delete'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.error,
                  minimumSize: const Size(0, AppSpacing.minTouchTarget),
                ),
                onPressed: enabled ? () => unawaited(_delete()) : null,
                child: Text(l10n.commonDelete),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One colour option of S15: a circle in the note colour (or, for no colour,
/// an empty circle with a slash), a check when it is chosen, read by the name
/// of the colour and as selected or not. At least 48 wide and tall to tap.
class _Swatch extends StatelessWidget {
  const new({
    required this.colorKey,
    required this.selected,
    required this.onTap,
  });

  final String? colorKey;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final name = dayNoteColorName(l10n, colorKey);
    const radius = BorderRadius.all(Radius.circular(AppRadius.full));
    final fill = colorKey == null ? null : dayNoteAccentOf(colors, colorKey);
    return Semantics(
      key: ValueKey('day-note-color-${colorKey ?? 'none'}'),
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: name,
      onTap: onTap,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            width: AppSpacing.minTouchTarget,
            height: AppSpacing.minTouchTarget,
            child: Center(
              child: Container(
                width: dayNoteSwatchSize,
                height: dayNoteSwatchSize,
                decoration: BoxDecoration(
                  color: fill,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? colors.onSurface : colors.outline,
                    width: selected ? 3 : 1,
                  ),
                ),
                child: colorKey == null
                    ? Icon(
                        Symbols.block_rounded,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      )
                    : selected
                    ? Icon(
                        Symbols.check_rounded,
                        size: 18,
                        color: colors.surface,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
