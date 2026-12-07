import 'dart:async';

import 'package:flutter/widgets.dart' show Locale;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/import_export/import_runner.dart';
import 'package:our_money/domain/import_export/import_template.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/import_export/export_labels.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'import_controller.g.dart';

/// Where the import screen (S35) stands.
enum ImportPhase {
  /// Nothing chosen: the template download and the file button.
  idle,

  /// The file is read on the device.
  reading,

  /// The file is not an import template ([ImportState.problem]).
  rejected,

  /// The preview: nothing is written until the owner confirms.
  preview,

  /// Rows are being written ([ImportState.written] of [ImportState.total]).
  importing,

  /// Every row is written.
  done,

  /// The network was lost; "Thử lại" continues.
  interrupted,

  /// A chunk was refused; "Thử lại" continues.
  failed,
}

/// The state of the import screen.
@immutable
final class ImportState {
  /// Creates a state.
  const new({
    this.phase = ImportPhase.idle,
    this.problem,
    this.parsed,
    this.plan,
    this.mapping = ImportMapping.none,
    this.batchId,
    this.written = 0,
    this.total = 0,
    this.templateFailed = false,
  });

  /// Where the screen stands.
  final ImportPhase phase;

  /// Why the file was refused, in [ImportPhase.rejected].
  final ImportFileProblem? problem;

  /// What the chosen file holds.
  final ParsedTemplate? parsed;

  /// The plan of the chosen file with [mapping].
  final ImportPlan? plan;

  /// The owner's choices for names the household does not have.
  final ImportMapping mapping;

  /// The `import_batch_id` of this import; kept over retries.
  final String? batchId;

  /// Rows written and confirmed.
  final int written;

  /// Rows the run writes.
  final int total;

  /// Whether the template download failed last.
  final bool templateFailed;

  /// A copy with the given fields replaced; [problem] is replaced as given.
  ImportState copyWith({
    ImportPhase? phase,
    ImportFileProblem? problem,
    ParsedTemplate? parsed,
    ImportPlan? plan,
    ImportMapping? mapping,
    String? batchId,
    int? written,
    int? total,
    bool? templateFailed,
  }) => ImportState(
    phase: phase ?? this.phase,
    problem: problem,
    parsed: parsed ?? this.parsed,
    plan: plan ?? this.plan,
    mapping: mapping ?? this.mapping,
    batchId: batchId ?? this.batchId,
    written: written ?? this.written,
    total: total ?? this.total,
    templateFailed: templateFailed ?? this.templateFailed,
  );
}

/// Runs the import from an Excel template (Story 9.1, S35): downloads the
/// template, reads the chosen file on the device, plans the import from the
/// household's single ledger ([bookSnapshotProvider]), and writes it through
/// the [ledgerWriterProvider] with [ImportRunner]. Only the owner reaches it.
@riverpod
class ImportController extends _$ImportController {
  @override
  ImportState build() => const ImportState();

  /// Shares or downloads the template file, in the language of [l10n].
  Future<void> downloadTemplate(AppLocalizations l10n) async {
    final file = importTemplateFile(
      exportLabelsOf(l10n, null),
      infoTitle: l10n.importTemplateInfoSheet,
      versionLabel: l10n.importTemplateVersionLabel,
    );
    final shared = await ref.read(fileSharerProvider).share([file]);
    if (ref.mounted) state = state.copyWith(templateFailed: !shared);
  }

  /// Opens the file picker and, for a file, reads and plans it. A cancelled
  /// pick changes nothing.
  Future<void> pickFile(AppLocalizations l10n) async {
    if (state.phase == ImportPhase.reading ||
        state.phase == ImportPhase.importing) {
      return;
    }
    final file = await ref.read(importFilePickerProvider).pickSpreadsheet();
    if (file == null || !ref.mounted) return;
    state = const ImportState(phase: ImportPhase.reading);
    // Reading runs a frame later, so "Đang đọc file…" shows first.
    await Future<void>.delayed(Duration.zero);
    Result<ParsedTemplate, ImportFileProblem> parsed;
    try {
      parsed = parseTemplate(
        file.bytes,
        labels: [
          exportLabelsOf(lookupAppLocalizations(const Locale('vi')), null),
          exportLabelsOf(lookupAppLocalizations(const Locale('en')), null),
        ],
      );
    } on Object {
      // A crafted file: the same answer as a file that is not a workbook.
      parsed = const Err(ImportFileProblem.unreadable);
    }
    if (!ref.mounted) return;
    switch (parsed) {
      case Err(:final error):
        state = ImportState(phase: ImportPhase.rejected, problem: error);
      case Ok(:final value):
        final batchId = newId();
        state = ImportState(
          phase: ImportPhase.preview,
          parsed: value,
          batchId: batchId,
          plan: _plan(value, ImportMapping.none, batchId, l10n),
        );
    }
  }

  /// Maps the account named [key] to [accountId], or creates it when
  /// `null`.
  void mapAccount(String key, String? accountId, AppLocalizations l10n) =>
      _remap(state.mapping.withAccount(key, accountId), l10n);

  /// Maps the category [key] to [categoryId], or creates it when `null`.
  void mapCategory(String key, String? categoryId, AppLocalizations l10n) =>
      _remap(state.mapping.withCategory(key, categoryId), l10n);

  void _remap(ImportMapping mapping, AppLocalizations l10n) {
    final parsed = state.parsed;
    final batchId = state.batchId;
    if (state.phase != ImportPhase.preview ||
        parsed == null ||
        batchId == null) {
      return;
    }
    state = state.copyWith(
      mapping: mapping,
      plan: _plan(parsed, mapping, batchId, l10n),
    );
  }

  /// Writes the plan; after an interruption it plans the file again, so
  /// the rows already written count as duplicates and are skipped.
  Future<void> start(AppLocalizations l10n) async {
    final parsed = state.parsed;
    final batchId = state.batchId;
    final writer = ref.read(ledgerWriterProvider);
    if (parsed == null ||
        batchId == null ||
        writer == null ||
        state.phase == ImportPhase.importing) {
      return;
    }
    final plan = _plan(parsed, state.mapping, batchId, l10n);
    if (plan == null) return;
    if (!plan.hasRows) {
      // Everything is written already (the last chunk was on its way when
      // the stop came): nothing is left to continue.
      if (state.phase != ImportPhase.preview) {
        state = state.copyWith(phase: ImportPhase.done, written: state.total);
      }
      return;
    }
    // After a stop, the rows written before it are duplicates now: they
    // count as written, so the progress keeps the original total.
    final total = state.phase == ImportPhase.preview
        ? plan.rowCount
        : state.total;
    final base = total - plan.rowCount;
    state = state.copyWith(
      phase: ImportPhase.importing,
      plan: plan,
      written: base,
      total: total,
    );
    final runner = ImportRunner(
      writer,
      isOnline: () => ref.read(isOnlineProvider).value ?? true,
    );
    final result = await runner.run(
      plan,
      onProgress: (written, _) {
        if (ref.mounted) state = state.copyWith(written: base + written);
      },
    );
    if (!ref.mounted) return;
    state = state.copyWith(
      phase: switch (result.status) {
        ImportRunStatus.completed => ImportPhase.done,
        ImportRunStatus.offline => ImportPhase.interrupted,
        ImportRunStatus.failed => ImportPhase.failed,
      },
      written: base + result.written,
    );
  }

  /// Back to choosing a file.
  void reset() => state = const ImportState();

  ImportPlan? _plan(
    ParsedTemplate parsed,
    ImportMapping mapping,
    String batchId,
    AppLocalizations l10n,
  ) {
    final household = ref.read(currentHouseholdProvider).value;
    if (household == null) return null;
    return planTemplateImport(
      parsed,
      ImportContext(
        householdId: household.id,
        snapshot: ref.read(bookSnapshotProvider),
        mainCurrency: household.mainCurrency,
        rates: ref.read(currencyRatesProvider).value ?? const {},
        subcategoriesEnabled: household.subcategoriesEnabled,
        batchId: batchId,
        feeCategoryName: l10n.importFeeCategoryName,
        mapping: mapping,
      ),
    );
  }
}

/// Whether the signed-in member may import: only the owner (S35).
bool canImport(CurrentHousehold? household) =>
    household != null && household.role == HouseholdRole.owner;
