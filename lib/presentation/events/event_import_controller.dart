import 'dart:async';
import 'dart:math' show max;

import 'package:flutter/widgets.dart' show Locale;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event_import.dart';
import 'package:our_money/domain/events/event_suggestions.dart';
import 'package:our_money/domain/events/guest_list.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/import_export/import_runner.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/events/event_excel_labels.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/events/guest_labels.dart';
import 'package:our_money/services/import_file_picker.dart' show PickedFile;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_import_controller.g.dart';

/// Where the event import screen (Story 15.6) stands.
enum EventImportPhase {
  /// Nothing chosen: the template download and the file button.
  idle,

  /// The file is read on the device.
  reading,

  /// The file is not an event file ([EventImportState.problem]).
  rejected,

  /// The preview: nothing is written until the member confirms.
  preview,

  /// Rows are being written ([EventImportState.written] of
  /// [EventImportState.total]).
  importing,

  /// Every row is written.
  done,

  /// The network was lost; "Thử lại" continues.
  interrupted,

  /// A chunk was refused; "Thử lại" continues.
  failed,
}

/// The state of the event import screen.
@immutable
final class EventImportState {
  /// Creates a state.
  const new({
    this.phase = EventImportPhase.idle,
    this.problem,
    this.parsed,
    this.plan,
    this.mapping = ImportMapping.none,
    this.batchId,
    this.written = 0,
    this.total = 0,
    this.guestTotal = 0,
    this.costTotal = 0,
    this.templateFailed = false,
  });

  /// Where the screen stands.
  final EventImportPhase phase;

  /// Why the file was refused, in [EventImportPhase.rejected].
  final EventFileProblem? problem;

  /// What the chosen file holds.
  final ParsedEventWorkbook? parsed;

  /// The plan of the chosen file with [mapping].
  final EventImportPlan? plan;

  /// The member's choices for names the household does not have.
  final ImportMapping mapping;

  /// The `import_batch_id` of this import; kept over retries.
  final String? batchId;

  /// Rows written and confirmed.
  final int written;

  /// Rows the run writes.
  final int total;

  /// How many guests this import writes in all (kept over retries).
  final int guestTotal;

  /// How many costs this import writes in all (kept over retries).
  final int costTotal;

  /// Whether the template download failed last.
  final bool templateFailed;

  /// A copy with the given fields replaced; [problem] is replaced as given.
  EventImportState copyWith({
    EventImportPhase? phase,
    EventFileProblem? problem,
    ParsedEventWorkbook? parsed,
    EventImportPlan? plan,
    ImportMapping? mapping,
    String? batchId,
    int? written,
    int? total,
    int? guestTotal,
    int? costTotal,
    bool? templateFailed,
  }) => EventImportState(
    phase: phase ?? this.phase,
    problem: problem,
    parsed: parsed ?? this.parsed,
    plan: plan ?? this.plan,
    mapping: mapping ?? this.mapping,
    batchId: batchId ?? this.batchId,
    written: written ?? this.written,
    total: total ?? this.total,
    guestTotal: guestTotal ?? this.guestTotal,
    costTotal: costTotal ?? this.costTotal,
    templateFailed: templateFailed ?? this.templateFailed,
  );

  // Counts only.
  @override
  String toString() => 'EventImportState(${phase.name}, $written/$total)';
}

/// Runs the import of an event's guests and costs from an Excel file (Story
/// 15.6): downloads the template, reads the chosen file on the device, plans
/// the import from the household's single ledger ([bookSnapshotProvider]), and
/// writes it through the [ledgerWriterProvider] with [ImportRunner]. Nothing
/// is uploaded and nothing is written until the member confirms.
@riverpod
class EventImportController extends _$EventImportController {
  @override
  EventImportState build(String eventId) => const EventImportState();

  /// Shares or downloads the template file, in the language of [l10n]: the
  /// household's categories and accounts as drop-downs. Works offline.
  Future<void> downloadTemplate(AppLocalizations l10n) async {
    var shared = false;
    try {
      final goldTypes =
          ref.read(householdGoldTypesProvider).value ?? const <GoldType>[];
      final file = eventTemplateFileFor(
        ref.read(bookSnapshotProvider),
        l10n,
        type: ref.read(eventProvider(eventId))?.eventType,
        goldTypes: goldTypes,
      );
      shared = await ref.read(fileSharerProvider).share([file]);
    } on Object {
      shared = false;
    }
    if (ref.mounted) state = state.copyWith(templateFailed: !shared);
  }

  /// Opens the file picker and, for a file, reads and plans it. A cancelled
  /// pick changes nothing.
  Future<void> pickFile(AppLocalizations l10n) async {
    if (state.phase == EventImportPhase.reading ||
        state.phase == EventImportPhase.importing) {
      return;
    }
    PickedFile? file;
    try {
      file = await ref.read(importFilePickerProvider).pickSpreadsheet();
    } on Object {
      if (ref.mounted) {
        state = const EventImportState(
          phase: EventImportPhase.rejected,
          problem: EventFileProblem.unreadable,
        );
      }
      return;
    }
    if (file == null || !ref.mounted) return;
    state = const EventImportState(phase: EventImportPhase.reading);
    // Reading runs a frame later, so "Đang đọc file…" shows first.
    await Future<void>.delayed(Duration.zero);
    Result<ParsedEventWorkbook, EventFileProblem> parsed;
    try {
      parsed = parseEventWorkbook(file.bytes, labels: allEventExcelLabels());
    } on Object {
      // A crafted file: the same answer as a file that is not a workbook.
      parsed = const Err(EventFileProblem.unreadable);
    }
    if (!ref.mounted) return;
    switch (parsed) {
      case Err(:final error):
        state = EventImportState(
          phase: EventImportPhase.rejected,
          problem: error,
        );
      case Ok(:final value):
        final planned = _planned(
          EventImportState(
            phase: EventImportPhase.preview,
            parsed: value,
            batchId: newId(),
          ),
          l10n,
        );
        state = planned == null
            ? const EventImportState()
            : planned.copyWith(
                guestTotal: planned.plan?.guestCount,
                costTotal: planned.plan?.costCount,
              );
    }
  }

  /// Maps the account named [key] to [accountId], or creates it when `null`.
  void mapAccount(String key, String? accountId, AppLocalizations l10n) =>
      _remap(state.mapping.withAccount(key, accountId), l10n);

  /// Maps the category [key] to [categoryId], or creates it when `null`.
  void mapCategory(String key, String? categoryId, AppLocalizations l10n) =>
      _remap(state.mapping.withCategory(key, categoryId), l10n);

  void _remap(ImportMapping mapping, AppLocalizations l10n) {
    if (state.phase != EventImportPhase.preview) return;
    final planned = _planned(state.copyWith(mapping: mapping), l10n);
    if (planned == null) return;
    state = planned.copyWith(
      guestTotal: planned.plan?.guestCount,
      costTotal: planned.plan?.costCount,
    );
  }

  /// Writes the plan; after an interruption it plans the file again, so the
  /// rows already written count as duplicates and are skipped.
  Future<void> start(AppLocalizations l10n) async {
    final writer = ref.read(ledgerWriterProvider);
    if (state.parsed == null ||
        state.batchId == null ||
        writer == null ||
        state.phase == EventImportPhase.importing) {
      return;
    }
    final planned = _planned(state, l10n);
    final plan = planned?.plan;
    if (plan == null) return;
    if (!plan.hasRows) {
      // Everything is written already (the last chunk was on its way when the
      // stop came): nothing is left to continue.
      if (state.phase != EventImportPhase.preview) {
        state = state.copyWith(
          phase: EventImportPhase.done,
          written: state.total,
        );
      }
      return;
    }
    final preview = state.phase == EventImportPhase.preview;
    // After a stop, the rows written before it are duplicates now: they count
    // as written, so the progress keeps the original total.
    final rows = plan.plan.rowCount;
    final total = max(preview ? rows : state.total, rows);
    final base = (total - rows).clamp(0, total);
    state = state.copyWith(
      phase: EventImportPhase.importing,
      plan: plan,
      written: base,
      total: total,
      guestTotal: preview ? plan.guestCount : state.guestTotal,
      costTotal: preview ? plan.costCount : state.costTotal,
    );
    final runner = ImportRunner(
      writer,
      isOnline: () =>
          !ref.mounted || (ref.read(isOnlineProvider).value ?? true),
      hold: ref.read(ledgerStoreProvider)?.holdSource,
    );
    // Closing the screen mid-run must not drop the state of a running import
    // (a reopened screen would offer a second run beside it).
    final keepAlive = ref.keepAlive();
    final ImportRunResult result;
    try {
      result = await runner.run(
        plan.plan,
        onProgress: (written, _) {
          if (ref.mounted) state = state.copyWith(written: base + written);
        },
      );
    } finally {
      keepAlive.close();
    }
    if (!ref.mounted) return;
    state = state.copyWith(
      phase: switch (result.status) {
        ImportRunStatus.completed => EventImportPhase.done,
        ImportRunStatus.offline => EventImportPhase.interrupted,
        ImportRunStatus.failed => EventImportPhase.failed,
      },
      written: base + result.written,
    );
  }

  /// Back to choosing a file.
  void reset() => state = const EventImportState();

  /// [base] with the file's rows planned in the household's ledger.
  EventImportState? _planned(EventImportState base, AppLocalizations l10n) {
    final household = ref.read(currentHouseholdProvider).value;
    final event = ref.read(eventProvider(eventId));
    final parsed = base.parsed;
    final batchId = base.batchId;
    if (household == null ||
        event == null ||
        parsed == null ||
        batchId == null) {
      return null;
    }
    final snapshot = ref.read(bookSnapshotProvider);
    final plan = planEventImport(
      parsed,
      EventImportContext(
        householdId: household.id,
        event: event,
        snapshot: snapshot,
        mainCurrency: household.mainCurrency,
        batchId: batchId,
        canCreate: household.role == HouseholdRole.owner,
        subcategoriesEnabled: household.subcategoriesEnabled,
        rates: ref.read(currencyRatesProvider).value ?? const {},
        goldTypes: ref.read(householdGoldTypesProvider).value ?? const [],
        mapping: base.mapping,
        knownRelations: guestRelationSuggestions(
          snapshot,
          fixed: [
            for (final language in const [Locale('vi'), Locale('en')])
              for (final relation in fixedRelationsFor(event.eventType))
                fixedRelationLabel(lookupAppLocalizations(language), relation),
          ],
        ),
        now: ref.read(appClockProvider)(),
      ),
    );
    return base.copyWith(plan: plan);
  }
}
