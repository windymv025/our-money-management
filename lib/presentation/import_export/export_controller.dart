import 'dart:async';

import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart' show WidgetRef;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/import_export/export_files.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/domain/import_export/ledger_json.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/nutrition/nutrition_export.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/import_export/export_labels.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'export_controller.g.dart';

/// Where an export of the export sheet (S19) stands.
enum ExportStatus {
  /// Nothing running: the sheet shows its main button.
  idle,

  /// The file is being made or handed over: "Đang tạo file…".
  working,

  /// The last export failed: "Không tạo được file" and "Thử lại".
  failed,
}

/// What an export makes: the [format] and the days ([range], every day
/// when `null`; always `null` for [ExportFormat.json]).
@immutable
final class ExportRequest {
  /// Creates the request.
  const new({required this.format, required this.range});

  /// The file format.
  final ExportFormat format;

  /// The days exported, or `null` for every day.
  final DayRange? range;

  @override
  bool operator ==(Object other) =>
      other is ExportRequest && other.format == format && other.range == range;

  @override
  int get hashCode => Object.hash(format, range);

  @override
  String toString() => 'ExportRequest(${format.name}, $range)';
}

/// Runs the exports of the export sheet (S19, Stories 5.1 and 5.2): makes
/// the files on the device from the household's single ledger
/// ([bookSnapshotProvider], never a query of its own, so it works offline),
/// then hands them to the [fileSharerProvider]. Its state is where the last
/// export stands.
@riverpod
class ExportController extends _$ExportController {
  @override
  ExportStatus build() {
    // Keeps the members' names loaded for the "Người ghi" column.
    ref.listen(memberNamesProvider, (_, _) {});
    // Keeps the gold types streaming (a provider nobody listens to pauses),
    // so `run` gets their first answer.
    ref
      ..listen(householdGoldTypesProvider, (_, _) {})
      ..listen(privateGoldTypesProvider, (_, _) {});
    return ExportStatus.idle;
  }

  /// Makes the files of [request] with the words of [l10n] and shares
  /// them; returns whether that worked. While it runs the state is
  /// [ExportStatus.working], then [ExportStatus.idle] or
  /// [ExportStatus.failed]. The files are made a frame later, so the
  /// progress shows first. While the ledger is on its first load (or has
  /// none to give), it fails at once rather than share empty tables; so
  /// does a JSON export while no household is shown, or while the members'
  /// names are not loaded (the file would lose them).
  ///
  /// [ExportFormat.json] makes one file of every entity, whatever the
  /// range ([encodeLedgerJson], [ledgerJsonFile]).
  Future<bool> run(ExportRequest request, AppLocalizations l10n) async {
    if (state == ExportStatus.working) return false;
    final ledgerState = ref.read(ledgerStateProvider);
    if (isLedgerLoading(ledgerState) || !ledgerState.hasValue) {
      state = ExportStatus.failed;
      return false;
    }
    if (request.format == ExportFormat.json) return await _runJson();
    // The gold types arrive on streams: wait for the first answer so a gold
    // currency is not read as an unknown one.
    state = ExportStatus.working;
    try {
      await ref.read(householdGoldTypesProvider.future);
      await ref.read(privateGoldTypesProvider.future);
    } on Object {
      // A failed stream must not leave the work stuck: use the types known.
    }
    if (!ref.mounted) return false;
    final snapshot = ref.read(bookSnapshotProvider);
    final labels = exportLabelsOf(l10n, ref.read(memberNamesProvider).value);
    final language = ref.read(appLanguageProvider);
    final today = ref.read(appTodayProvider);
    final now = ref.read(appClockProvider)();
    final sharer = ref.read(fileSharerProvider);
    await SchedulerBinding.instance.endOfFrame;
    var shared = false;
    try {
      final range = request.range;
      final files = buildExportFiles(
        request.format,
        ledgerExportTables(
          snapshot,
          labels: labels,
          range: range,
          goldTypes: ref.read(goldTypesByCodeProvider),
        ),
        range: range,
        today: today,
        info: ExportInfo(
          title: l10n.exportSheetInfo,
          rows: [
            (
              l10n.exportInfoFormatVersion,
              const ExportNumber(exportFormatVersion, 0),
            ),
            (
              l10n.exportInfoRange,
              ExportText(
                range == null
                    ? l10n.exportRangeAll
                    : bookRangeText(l10n, language, range),
              ),
            ),
            (l10n.exportInfoExportedAt, ExportText(exportMomentText(now))),
          ],
        ),
      );
      shared = await sharer.share(files);
    } on Object {
      shared = false;
    }
    if (ref.mounted) {
      state = shared ? ExportStatus.idle : ExportStatus.failed;
    }
    return shared;
  }

  /// The JSON export (Story 5.2): one `ourmoney-all-<today>.json` of the
  /// whole snapshot, deleted entities included.
  Future<bool> _runJson() async {
    final household = ref.read(currentHouseholdProvider).value;
    if (household == null) {
      state = ExportStatus.failed;
      return false;
    }
    final memberNames = ref.read(memberNamesProvider).value;
    if (memberNames == null) {
      state = ExportStatus.failed;
      return false;
    }
    // The gold types arrive on streams: wait for the first answer so a gold
    // currency is not read as an unknown one.
    state = ExportStatus.working;
    try {
      await ref.read(householdGoldTypesProvider.future);
      await ref.read(privateGoldTypesProvider.future);
    } on Object {
      // A failed stream must not leave the work stuck: use the types known.
    }
    if (!ref.mounted) return false;
    final snapshot = ref.read(bookSnapshotProvider);
    final today = ref.read(appTodayProvider);
    final now = ref.read(appClockProvider)();
    final sharer = ref.read(fileSharerProvider);
    await SchedulerBinding.instance.endOfFrame;
    var shared = false;
    try {
      final json = encodeLedgerJson(
        snapshot,
        household: LedgerJsonHousehold.of(household),
        memberNames: memberNames,
        exportedAt: now,
        goldTypes: ref.read(goldTypesByCodeProvider).values.toList(),
        nutrition: nutritionExportOf(
          readyNutrition(ref.read(nutritionStateProvider)),
          ref.read(nutritionSettingsProvider).value,
        ),
      );
      shared = await sharer.share([ledgerJsonFile(json, today: today)]);
    } on Object {
      shared = false;
    }
    if (ref.mounted) {
      state = shared ? ExportStatus.idle : ExportStatus.failed;
    }
    return shared;
  }

  /// Back to [ExportStatus.idle] after a failure, when the user changes a
  /// choice.
  void reset() {
    if (state == ExportStatus.failed) state = ExportStatus.idle;
  }
}

/// [moment] on the device clock as `dd/MM/yyyy HH:mm`, the "Thời điểm
/// xuất" of the info sheet.
String exportMomentText(DateTime moment) {
  final local = moment.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// "Xuất ra file" (Story 5.1): shares one `.xlsx` file
/// ([unsyncedExportFile]) with the transactions of changes not on the
/// server ([unsyncedTransactionsTable]), read by [transactions], with the
/// names of [snapshot] (by default none: accounts and categories by ID)
/// and [memberNames]. Returns whether it worked; drops nothing.
Future<bool> exportUnsynced(
  WidgetRef ref, {
  required AppLocalizations l10n,
  required FutureOr<List<Transaction>> Function() transactions,
  LedgerSnapshot? snapshot,
  Map<String, String?>? memberNames,
}) async {
  final sharer = ref.read(fileSharerProvider);
  final today = ref.read(appTodayProvider);
  try {
    final table = unsyncedTransactionsTable(
      await transactions(),
      snapshot ?? LedgerSnapshot(),
      labels: exportLabelsOf(l10n, memberNames),
    );
    return await sharer.share([unsyncedExportFile(table, today: today)]);
  } on Object {
    return false;
  }
}
