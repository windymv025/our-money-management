import 'dart:async';
import 'dart:math' show max;

import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/import_runner.dart'
    show ImportRunResult, ImportRunStatus;
import 'package:our_money/domain/import_export/nutrition_workbook.dart';
import 'package:our_money/domain/nutrition/nutrition_import.dart';
import 'package:our_money/domain/nutrition/nutrition_import_use_cases.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionState;
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/services/import_file_picker.dart' show PickedFile;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'nutrition_import_controller.g.dart';

/// Where the import flow of the family workbook (S69, Story 21.6) stands.
enum NutritionImportPhase {
  /// Nothing chosen: the file button and the imports so far.
  idle,

  /// The file is read on the device.
  reading,

  /// The file cannot be used ([NutritionImportState.problem]).
  rejected,

  /// Who is who: each person of the file gets a profile, or is skipped.
  mapping,

  /// The preview: nothing is written until the member confirms.
  preview,

  /// Records are being written.
  importing,

  /// Every record is written.
  done,

  /// The network was lost; "Thử lại" continues.
  interrupted,

  /// A chunk was refused; "Thử lại" continues.
  failed,
}

/// The state of the import flow.
@immutable
final class NutritionImportState {
  /// Creates a state.
  const new({
    this.phase = NutritionImportPhase.idle,
    this.problem,
    this.parsed,
    this.choices = const {},
    this.consents = const {},
    this.updateFoods = const {},
    this.plan,
    this.batchId,
    this.written = 0,
    this.total = 0,
    this.batchIds = const {},
  });

  /// Where the flow stands.
  final NutritionImportPhase phase;

  /// Why the file was refused, in [NutritionImportPhase.rejected].
  final NutritionFileProblem? problem;

  /// What the chosen file holds.
  final ParsedNutritionWorkbook? parsed;

  /// The profile chosen for each person of the file, by person key.
  final Map<String, PersonChoice> choices;

  /// The people (by key) whose new profile is agreed to.
  final Set<String> consents;

  /// The normalized names of the foods to update from the file.
  final Set<String> updateFoods;

  /// The plan with the choices so far.
  final NutritionImportPlan? plan;

  /// The `import_batch_id` of this import; kept over retries.
  final String? batchId;

  /// Records written and confirmed.
  final int written;

  /// Records the run writes.
  final int total;

  /// The batches "Hoàn tác lần nhập" undoes after the run (kept over retries).
  final Set<String> batchIds;

  /// The people whose new profile still lacks the member's agreement.
  Iterable<String> get consentsMissing {
    final created = {...?plan?.newProfiles.map((profile) => profile.id)};
    return [
      for (final person in plan?.people ?? const <PersonPlan>[])
        if (created.contains(person.profileId) &&
            !consents.contains(person.key))
          person.key,
    ];
  }

  /// A copy with the given fields replaced; [problem] is replaced as given.
  NutritionImportState copyWith({
    NutritionImportPhase? phase,
    NutritionFileProblem? problem,
    ParsedNutritionWorkbook? parsed,
    Map<String, PersonChoice>? choices,
    Set<String>? consents,
    Set<String>? updateFoods,
    NutritionImportPlan? plan,
    String? batchId,
    int? written,
    int? total,
    Set<String>? batchIds,
  }) => NutritionImportState(
    phase: phase ?? this.phase,
    problem: problem,
    parsed: parsed ?? this.parsed,
    choices: choices ?? this.choices,
    consents: consents ?? this.consents,
    updateFoods: updateFoods ?? this.updateFoods,
    plan: plan ?? this.plan,
    batchId: batchId ?? this.batchId,
    written: written ?? this.written,
    total: total ?? this.total,
    batchIds: batchIds ?? this.batchIds,
  );

  // Counts only: the file holds meal data.
  @override
  String toString() => 'NutritionImportState(${phase.name}, $written/$total)';
}

/// Runs the import of the family workbook (Story 21.6): reads the chosen file
/// on the device, plans it against the household's nutrition data and writes
/// it through the writer with [NutritionImportUseCases]. Nothing is uploaded
/// and nothing is written until the member confirms.
@riverpod
class NutritionImportController extends _$NutritionImportController {
  @override
  NutritionImportState build() => const NutritionImportState();

  /// Opens the file picker and, for a file, reads it and plans it. A
  /// cancelled pick changes nothing.
  Future<void> pickFile() async {
    if (state.phase == NutritionImportPhase.reading ||
        state.phase == NutritionImportPhase.importing) {
      return;
    }
    if (_nutrition() == null) return;
    PickedFile? file;
    try {
      file = await ref.read(importFilePickerProvider).pickSpreadsheet();
    } on Object {
      if (ref.mounted) {
        state = const NutritionImportState(
          phase: NutritionImportPhase.rejected,
          problem: NutritionFileProblem.unreadable,
        );
      }
      return;
    }
    if (file == null || !ref.mounted) return;
    state = const NutritionImportState(phase: NutritionImportPhase.reading);
    // Reading runs a frame later, so "Đang đọc file…" shows first.
    await Future<void>.delayed(Duration.zero);
    final Result<ParsedNutritionWorkbook, NutritionFileProblem> parsed;
    try {
      parsed = parseNutritionWorkbook(file.bytes);
    } on Object {
      if (ref.mounted) {
        state = const NutritionImportState(
          phase: NutritionImportPhase.rejected,
          problem: NutritionFileProblem.unreadable,
        );
      }
      return;
    }
    if (!ref.mounted) return;
    switch (parsed) {
      case Err(:final error):
        state = NutritionImportState(
          phase: NutritionImportPhase.rejected,
          problem: error,
        );
      case Ok(:final value):
        final nutrition = _nutrition();
        if (nutrition == null) {
          state = const NutritionImportState();
          return;
        }
        state = _planned(
          NutritionImportState(
            phase: NutritionImportPhase.mapping,
            parsed: value,
            choices: defaultPersonChoices(value, nutrition),
            batchId: newId(),
          ),
        );
    }
  }

  /// Chooses what the person [key] of the file is.
  void choose(String key, PersonChoice choice) {
    if (state.phase != NutritionImportPhase.mapping) return;
    state = _planned(
      state.copyWith(
        choices: {...state.choices, key: choice},
        consents: {...state.consents}..remove(key),
      ),
    );
  }

  /// Records whether the new profile of the person [key] is agreed to.
  void consent(String key, {required bool agreed}) {
    if (state.phase != NutritionImportPhase.mapping) return;
    final next = {...state.consents};
    if (agreed) {
      next.add(key);
    } else {
      next.remove(key);
    }
    state = state.copyWith(consents: next);
  }

  /// Goes to the preview.
  void next() {
    if (state.phase != NutritionImportPhase.mapping) return;
    final planned = _planned(state);
    final plan = planned.plan;
    if (plan == null || plan.blocked || planned.consentsMissing.isNotEmpty) {
      return;
    }
    state = planned.copyWith(phase: NutritionImportPhase.preview);
  }

  /// Goes one step back; from the first step, to choosing a file.
  void back() {
    switch (state.phase) {
      case NutritionImportPhase.preview:
        state = state.copyWith(phase: NutritionImportPhase.mapping);
      case NutritionImportPhase.mapping:
        state = const NutritionImportState();
      case _:
        break;
    }
  }

  /// Chooses between the app's food [key] (a normalized name) and the one of
  /// the file.
  void updateFood(String key, {required bool fromFile}) {
    if (state.phase != NutritionImportPhase.preview) return;
    final next = {...state.updateFoods};
    if (fromFile) {
      next.add(key);
    } else {
      next.remove(key);
    }
    state = _planned(state.copyWith(updateFoods: next));
  }

  /// Writes the plan; after an interruption it plans the file again, so the
  /// records already written count as existing and are skipped.
  Future<void> start({
    required String locale,
    required int policyVersion,
  }) async {
    final backend = ref.read(nutritionBackendProvider);
    final writer = ref.read(nutritionWriterProvider);
    final scope = ref.read(nutritionScopeProvider);
    if (state.parsed == null ||
        state.batchId == null ||
        backend == null ||
        writer == null ||
        scope == null ||
        !_canStart(state.phase)) {
      return;
    }
    final planned = _planned(state);
    final plan = planned.plan;
    if (plan == null || plan.blocked || planned.consentsMissing.isNotEmpty) {
      return;
    }
    final preview = state.phase == NutritionImportPhase.preview;
    if (!plan.hasRows) {
      // Everything is written already: nothing is left to continue.
      if (!preview) {
        state = planned.copyWith(
          phase: NutritionImportPhase.done,
          written: state.total,
        );
      }
      return;
    }
    final rows = plan.rowCount;
    final total = max(preview ? rows : state.total, rows);
    final base = (total - rows).clamp(0, total);
    state = planned.copyWith(
      phase: NutritionImportPhase.importing,
      written: base,
      total: total,
      batchIds: {...state.batchIds, ...plan.batchIds},
    );
    final useCases = NutritionImportUseCases(
      backend: backend,
      writer: writer,
      scope: scope,
      isOnline: () =>
          !ref.mounted || (ref.read(isOnlineProvider).value ?? true),
    );
    // Closing the screen mid-run must not drop the state of a running import.
    final keepAlive = ref.keepAlive();
    final ImportRunResult result;
    try {
      result = await useCases.run(
        plan,
        ownMembershipId: ref.read(ownMembershipIdProvider),
        policyVersion: policyVersion,
        locale: locale,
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
        ImportRunStatus.completed => NutritionImportPhase.done,
        ImportRunStatus.offline => NutritionImportPhase.interrupted,
        ImportRunStatus.failed => NutritionImportPhase.failed,
      },
      written: base + result.written,
    );
  }

  static bool _canStart(NutritionImportPhase phase) =>
      phase == NutritionImportPhase.preview ||
      phase == NutritionImportPhase.interrupted ||
      phase == NutritionImportPhase.failed;

  /// Back to choosing a file.
  void reset() => state = const NutritionImportState();

  NutritionState? _nutrition() =>
      readyNutrition(ref.read(nutritionStateProvider));

  /// [base] with the file planned in the household's nutrition data.
  NutritionImportState _planned(NutritionImportState base) {
    final parsed = base.parsed;
    final batchId = base.batchId;
    final scope = ref.read(nutritionScopeProvider);
    final nutrition = _nutrition();
    if (parsed == null ||
        batchId == null ||
        scope == null ||
        nutrition == null) {
      return base;
    }
    return base.copyWith(
      plan: planNutritionImport(
        parsed,
        NutritionImportContext(
          householdId: scope.householdId,
          batchId: batchId,
          state: nutrition,
          now: ref.read(appClockProvider)(),
          choices: base.choices,
          updateFoods: base.updateFoods,
        ),
      ),
    );
  }
}

/// Where an undo of an import stands.
@immutable
final class NutritionUndoState {
  /// Creates a state.
  const new({this.running = false, this.done = 0, this.total = 0});

  /// Whether an undo is running.
  final bool running;

  /// Records deleted and confirmed.
  final int done;

  /// Records the undo deletes.
  final int total;

  @override
  String toString() => 'NutritionUndoState($running, $done/$total)';
}

/// Undoes imports of the family workbook: soft-deletes every live record that
/// carries one of the `import_batch_id`s, through the writer.
@riverpod
class NutritionImportUndo extends _$NutritionImportUndo {
  @override
  NutritionUndoState build() => const NutritionUndoState();

  /// Undoes the imports [batchIds]; tells how it ended. The stop of a run
  /// leaves what was deleted deleted, and the same call finishes it.
  Future<ImportRunStatus> undo(Set<String> batchIds) async {
    final backend = ref.read(nutritionBackendProvider);
    final writer = ref.read(nutritionWriterProvider);
    final scope = ref.read(nutritionScopeProvider);
    final nutrition = readyNutrition(ref.read(nutritionStateProvider));
    if (state.running ||
        backend == null ||
        writer == null ||
        scope == null ||
        nutrition == null) {
      return ImportRunStatus.failed;
    }
    final useCases = NutritionImportUseCases(
      backend: backend,
      writer: writer,
      scope: scope,
      isOnline: () =>
          !ref.mounted || (ref.read(isOnlineProvider).value ?? true),
    );
    state = const NutritionUndoState(running: true);
    final keepAlive = ref.keepAlive();
    final ImportRunResult result;
    try {
      result = await useCases.undo(
        nutrition,
        batchIds,
        onProgress: (done, total) {
          if (ref.mounted) {
            state = NutritionUndoState(running: true, done: done, total: total);
          }
        },
      );
    } finally {
      keepAlive.close();
    }
    if (ref.mounted) state = const NutritionUndoState();
    return result.status;
  }
}
