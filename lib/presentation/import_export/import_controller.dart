import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Locale;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/import_export/money_manager_backup_reader.dart';
import 'package:our_money/domain/accounts/account.dart' show AccountType;
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/import_export/import_runner.dart';
import 'package:our_money/domain/import_export/import_template.dart';
import 'package:our_money/domain/import_export/redo_checklist.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart' show LedgerSnapshot;
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_type_labels.dart'
    show defaultGroupName;
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/import_export/export_labels.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'import_controller.g.dart';

/// What the owner imports from (S35).
enum ImportSource {
  /// The OurMoney Excel template (Story 9.1).
  template,

  /// A Money Manager Excel export (Story 9.2).
  moneyManager,

  /// A Money Manager backup file, `.mmbak` (Story 9.5).
  moneyManagerBackup;

  /// Whether the source is a Money Manager file, export or backup.
  bool get isMoneyManager => this != template;
}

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
    this.source = ImportSource.template,
    this.phase = ImportPhase.idle,
    this.problem,
    this.parsed,
    this.moneyManager,
    this.conversion,
    this.choices = const {},
    this.plan,
    this.mapping = ImportMapping.none,
    this.batchId,
    this.written = 0,
    this.total = 0,
    this.templateFailed = false,
    this.redoBaseline = const RedoCounts(),
    this.redoTicked = const {},
  });

  /// What the owner imports from.
  final ImportSource source;

  /// Where the screen stands.
  final ImportPhase phase;

  /// Why the file was refused, in [ImportPhase.rejected].
  final ImportFileProblem? problem;

  /// What the chosen file holds, as import rows.
  final ParsedTemplate? parsed;

  /// For a Money Manager file: what it holds as read.
  final ParsedMoneyManager? moneyManager;

  /// For a Money Manager file: the accounts, setups and rows to check.
  final MoneyManagerConversion? conversion;

  /// For a Money Manager file: what the owner said about each new account,
  /// by account key.
  final Map<String, MoneyManagerChoice> choices;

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

  /// The recurring rules, templates and installment plans the household had
  /// when the import ended (Story 9.3).
  final RedoCounts redoBaseline;

  /// The items to redo the owner ticked by hand.
  final Set<RedoItem> redoTicked;

  /// A copy with the given fields replaced; [problem] is replaced as given.
  ImportState copyWith({
    ImportSource? source,
    ImportPhase? phase,
    ImportFileProblem? problem,
    ParsedTemplate? parsed,
    ParsedMoneyManager? moneyManager,
    MoneyManagerConversion? conversion,
    Map<String, MoneyManagerChoice>? choices,
    ImportPlan? plan,
    ImportMapping? mapping,
    String? batchId,
    int? written,
    int? total,
    bool? templateFailed,
    RedoCounts? redoBaseline,
    Set<RedoItem>? redoTicked,
  }) => ImportState(
    source: source ?? this.source,
    phase: phase ?? this.phase,
    problem: problem,
    parsed: parsed ?? this.parsed,
    moneyManager: moneyManager ?? this.moneyManager,
    conversion: conversion ?? this.conversion,
    choices: choices ?? this.choices,
    plan: plan ?? this.plan,
    mapping: mapping ?? this.mapping,
    batchId: batchId ?? this.batchId,
    written: written ?? this.written,
    total: total ?? this.total,
    templateFailed: templateFailed ?? this.templateFailed,
    redoBaseline: redoBaseline ?? this.redoBaseline,
    redoTicked: redoTicked ?? this.redoTicked,
  );
}

/// Runs the import from an Excel template (Story 9.1, S35): downloads the
/// template, reads the chosen file on the device, plans the import from the
/// household's single ledger ([bookSnapshotProvider]), and writes it through
/// the [ledgerWriterProvider] with [ImportRunner]. Only the owner reaches it.
@riverpod
class ImportController extends _$ImportController {
  @override
  ImportState build() {
    // Keeps the gold types streaming (a provider nobody listens to pauses),
    // so a file is read with their first answer.
    ref
      ..listen(householdGoldTypesProvider, (_, _) {})
      ..listen(privateGoldTypesProvider, (_, _) {});
    return const ImportState();
  }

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

  /// Chooses what to import from; it starts over with that source.
  void selectSource(ImportSource source) {
    if (state.phase == ImportPhase.reading ||
        state.phase == ImportPhase.importing ||
        state.source == source) {
      return;
    }
    state = ImportState(source: source);
  }

  /// Opens the file picker and, for a file, reads and plans it. A cancelled
  /// pick changes nothing.
  Future<void> pickFile(AppLocalizations l10n) async {
    if (state.phase == ImportPhase.reading ||
        state.phase == ImportPhase.importing) {
      return;
    }
    final picker = ref.read(importFilePickerProvider);
    final source = state.source;
    final file = source == ImportSource.moneyManagerBackup
        ? await picker.pickBackup()
        : await picker.pickSpreadsheet();
    if (file == null || !ref.mounted) return;
    try {
      await ref.read(householdGoldTypesProvider.future);
      await ref.read(privateGoldTypesProvider.future);
    } on Object {
      // A failed stream must not leave the work stuck: use the types known.
    }
    // The owner may have chosen another source while the dialog was open:
    // the file was picked for the old one.
    if (!ref.mounted || state.source != source) return;
    state = ImportState(source: source, phase: ImportPhase.reading);
    // Reading runs a frame later, so "Đang đọc file…" shows first.
    await Future<void>.delayed(Duration.zero);
    if (source == ImportSource.moneyManagerBackup) {
      await _readBackup(file.bytes, l10n);
      return;
    }
    if (source == ImportSource.moneyManager) {
      _readMoneyManager(file.bytes, l10n);
      return;
    }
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
        state =
            _planned(
              ImportState(
                phase: ImportPhase.preview,
                parsed: value,
                batchId: batchId,
              ),
              l10n,
            ) ??
            const ImportState();
    }
  }

  void _readMoneyManager(Uint8List bytes, AppLocalizations l10n) {
    Result<ParsedMoneyManager, ImportFileProblem> parsed;
    try {
      parsed = parseMoneyManager(bytes);
    } on Object {
      parsed = const Err(ImportFileProblem.unreadable);
    }
    _previewMoneyManager(parsed, ImportSource.moneyManager, l10n);
  }

  /// Reads a backup in memory (the file never leaves the device) and
  /// shows the preview.
  Future<void> _readBackup(Uint8List bytes, AppLocalizations l10n) async {
    Result<ParsedMoneyManager, ImportFileProblem> parsed;
    try {
      parsed = switch (await readMoneyManagerBackup(bytes)) {
        Ok(:final value) => parseMoneyManagerBackup(value),
        Err(:final error) => Err(error),
      };
    } on Object {
      // A crafted file: the same answer as a file that cannot be read.
      parsed = const Err(ImportFileProblem.unreadable);
    }
    // The owner may have left the source while the file was being read.
    if (!ref.mounted ||
        state.phase != ImportPhase.reading ||
        state.source != ImportSource.moneyManagerBackup) {
      return;
    }
    _previewMoneyManager(parsed, ImportSource.moneyManagerBackup, l10n);
  }

  void _previewMoneyManager(
    Result<ParsedMoneyManager, ImportFileProblem> parsed,
    ImportSource source,
    AppLocalizations l10n,
  ) {
    if (!ref.mounted) return;
    final household = ref.read(currentHouseholdProvider).value;
    switch (parsed) {
      case Err(:final error):
        state = ImportState(
          source: source,
          phase: ImportPhase.rejected,
          problem: error,
        );
      case Ok(:final value)
          when household != null &&
              value.mainCurrency != household.mainCurrency:
        state = ImportState(
          source: source,
          phase: ImportPhase.rejected,
          problem: ImportFileProblem.otherMainCurrency,
        );
      case Ok(:final value):
        state =
            _planned(
              ImportState(
                source: source,
                phase: ImportPhase.preview,
                moneyManager: value,
                batchId: newId(),
              ),
              l10n,
            ) ??
            ImportState(source: source);
    }
  }

  /// Sets what the owner says about the new account [key] (Money Manager).
  /// With [replan] false (a balance being typed) only the choice is kept:
  /// planning the whole file again waits for the next full change, and
  /// [start] plans it from the choices anyway.
  void setChoice(
    String key,
    MoneyManagerChoice choice,
    AppLocalizations l10n, {
    bool replan = true,
  }) {
    if (state.phase != ImportPhase.preview) return;
    final next = state.copyWith(choices: {...state.choices, key: choice});
    if (replan) {
      _replan(next, l10n);
    } else {
      state = next;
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
    if (state.phase != ImportPhase.preview) return;
    _replan(state.copyWith(mapping: mapping), l10n);
  }

  void _replan(ImportState next, AppLocalizations l10n) {
    if (next.batchId == null) return;
    final planned = _planned(next, l10n);
    if (planned != null) state = planned;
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
    final plan = _planned(state, l10n)?.plan;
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
      isOnline: () =>
          !ref.mounted || (ref.read(isOnlineProvider).value ?? true),
      hold: ref.read(ledgerStoreProvider)?.holdSource,
    );
    // Closing the screen mid-run must not drop the state of a running import
    // (a reopened screen shows its progress, not a second run beside it).
    final keepAlive = ref.keepAlive();
    final ImportRunResult result;
    try {
      result = await runner.run(
        plan,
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
        ImportRunStatus.completed => ImportPhase.done,
        ImportRunStatus.offline => ImportPhase.interrupted,
        ImportRunStatus.failed => ImportPhase.failed,
      },
      written: base + result.written,
      redoBaseline: result.status == ImportRunStatus.completed
          ? redoCountsOf(ref.read(bookSnapshotProvider))
          : null,
    );
  }

  /// Ticks or unticks [item] of the list to redo.
  void toggleRedo(RedoItem item, {required bool done}) {
    final ticked = {...state.redoTicked};
    if (done) {
      ticked.add(item);
    } else {
      ticked.remove(item);
    }
    state = state.copyWith(redoTicked: ticked);
  }

  /// Back to choosing a file.
  void reset() => state = const ImportState();

  /// [base] with the file's rows planned in the household's ledger: for a
  /// Money Manager file the rows are made from the owner's choices first.
  ImportState? _planned(ImportState base, AppLocalizations l10n) {
    final household = ref.read(currentHouseholdProvider).value;
    final batchId = base.batchId;
    if (household == null || batchId == null) return null;
    final snapshot = ref.read(bookSnapshotProvider);
    final rates = ref.read(currencyRatesProvider).value ?? const {};
    final file = base.moneyManager;
    var parsed = base.parsed;
    MoneyManagerConversion? conversion;
    if (base.source.isMoneyManager && file != null) {
      conversion = convertMoneyManager(
        file,
        mainCurrency: household.mainCurrency,
        rates: rates,
        choices: base.choices,
        forcedCurrency: (key) => _existingCurrency(snapshot, base.mapping, key),
      );
      parsed = conversion.parsed;
    }
    if (parsed == null) return null;
    final plan = planTemplateImport(
      parsed,
      ImportContext(
        householdId: household.id,
        snapshot: snapshot,
        mainCurrency: household.mainCurrency,
        rates: rates,
        goldTypes: ref
            .read(goldTypesByCodeProvider)
            .values
            .where((type) => type.visibility is SharedGoldType)
            .toList(),
        privateGoldTypes: ref
            .read(goldTypesByCodeProvider)
            .values
            .where((type) => type.visibility is PrivateGoldType)
            .toList(),
        subcategoriesEnabled: household.subcategoriesEnabled,
        batchId: batchId,
        feeCategoryName: l10n.importFeeCategoryName,
        adjustmentCategoryName: l10n.balanceAdjustmentCategoryName,
        accountSetups: conversion?.setups ?? const {},
        groupNames: {
          for (final type in AccountType.values)
            type: defaultGroupName(l10n, type),
        },
        mapping: base.mapping,
        source: file == null || conversion == null
            ? importTemplateSource
            : file.source,
        now: ref.read(appClockProvider)(),
      ),
    );
    return base.copyWith(parsed: parsed, conversion: conversion, plan: plan);
  }

  /// The currency of the account the household has for the file's account
  /// [key]: the one the owner mapped it to, or the one with that name.
  String? _existingCurrency(
    LedgerSnapshot snapshot,
    ImportMapping mapping,
    String key,
  ) {
    final mapped = mapping.accounts[key];
    if (mapped != null) {
      final account = snapshot.account(mapped);
      if (account != null && account.deletedAt == null) return account.currency;
    }
    for (final account in snapshot.accounts) {
      if (account.deletedAt == null && importAccountKey(account.name) == key) {
        return account.currency;
      }
    }
    return null;
  }
}

/// Whether the signed-in member may import: only the owner (S35).
bool canImport(CurrentHousehold? household) =>
    household != null && household.role == HouseholdRole.owner;
