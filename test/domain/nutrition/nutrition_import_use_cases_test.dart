import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/import_runner.dart'
    show ImportRunResult, ImportRunStatus;
import 'package:our_money/domain/import_export/nutrition_workbook.dart';
import 'package:our_money/domain/nutrition/nutrition_import.dart';
import 'package:our_money/domain/nutrition/nutrition_import_use_cases.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_store.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';

const _scope = NutritionScope(householdId: 'h1', uid: 'u1');

/// A writer that refuses every call from the [failAt]-th on (1-based).
final class _StoppingWriter implements NutritionWriter {
  new(this._inner, {required this.failAt});

  final NutritionWriter _inner;
  final int failAt;
  int calls = 0;

  @override
  Future<Result<List<NutritionBatch>, Failure>> write(
    List<NutritionChange> changes,
  ) {
    calls++;
    if (calls >= failAt) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    return _inner.write(changes);
  }
}

/// A writer whose batches are taken on the device, and then the server
/// either refuses them ([refuse]) or never answers.
final class _AnsweringWriter implements NutritionWriter {
  new({required this.refuse});

  final bool refuse;
  int calls = 0;

  @override
  Future<Result<List<NutritionBatch>, Failure>> write(
    List<NutritionChange> changes,
  ) {
    calls++;
    return Future.value(
      Ok([
        NutritionBatch(
          writeId: 'w$calls',
          editedAt: DateTime.utc(2026, 12, 14),
          changes: changes,
          confirmed: refuse
              ? Future.value(const Err(SyncRejectedFailure()))
              : Completer<Result<void, Failure>>().future,
        ),
      ]),
    );
  }
}

void main() {
  late ParsedNutritionWorkbook sample;
  late MemoryNutritionServer server;
  late MemoryNutritionBackend backend;
  late NutritionStore store;
  late NutritionWriter writer;
  var online = true;
  var clock = DateTime.utc(2026, 12, 14, 8);

  setUpAll(() {
    final result = parseNutritionWorkbook(
      File('test/fixtures/nutrition/nutrition_family_sample.xlsx')
          .readAsBytesSync(),
    );
    sample =
        (result as Ok<ParsedNutritionWorkbook, NutritionFileProblem>).value;
  });

  setUp(() {
    online = true;
    clock = DateTime.utc(2026, 12, 14, 8);
    server = MemoryNutritionServer();
    backend = MemoryNutritionBackend(server, clock: () => clock);
    store = NutritionStore(backend.repository(_scope));
    writer = OptimisticNutritionWriter(backend.writer(_scope), store);
  });

  tearDown(() => store.dispose());

  NutritionImportUseCases useCases({NutritionWriter? over, int chunk = 100}) =>
      NutritionImportUseCases(
        backend: backend,
        writer: over ?? writer,
        scope: _scope,
        isOnline: () => online && backend.online,
        chunkSize: chunk,
        pollInterval: const Duration(milliseconds: 10),
      );

  NutritionImportPlan plan({String batchId = 'batch-1'}) => planNutritionImport(
    sample,
    NutritionImportContext(
      householdId: 'h1',
      batchId: batchId,
      state: store.current,
      now: clock,
      choices: defaultPersonChoices(sample, store.current),
    ),
  );

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 5));

  Future<ImportRunResult> run(
    NutritionImportUseCases cases,
    NutritionImportPlan toRun, {
    void Function(int, int)? onProgress,
  }) => cases.run(
    toRun,
    ownMembershipId: 'm1',
    policyVersion: 2,
    locale: 'vi',
    onProgress: onProgress,
  );

  test('writes every record and records a consent per new profile', () async {
    final toRun = plan();
    final progress = <(int, int)>[];
    final result = await run(
      useCases(chunk: 50),
      toRun,
      onProgress: (written, total) => progress.add((written, total)),
    );
    expect(result.status, ImportRunStatus.completed);
    expect(result.written, toRun.rowCount);
    expect(progress.last, (toRun.rowCount, toRun.rowCount));
    expect(progress.length, greaterThan(1));
    expect(backend.profileConsents, hasLength(2));
    expect(backend.profileConsents.first.subjectIsSelf, isFalse);
    final profiles = server.documents(nutritionProfilesCollection);
    expect(profiles, hasLength(2));
    expect(
      profiles.values.every(
        (doc) => (doc['consent_id']! as String).startsWith('profile-consent-'),
      ),
      isTrue,
    );
    expect(
      profiles.values.every((doc) => doc['import_batch_id'] == 'batch-1'),
      isTrue,
    );
    expect(server.documents(nutritionFoodsCollection), hasLength(30));
    expect(
      server.documents(nutritionPlanItemsCollection),
      hasLength(toRun.newItems),
    );
    expect(server.documents(nutritionWeightsCollection), hasLength(12));
  });

  test('a second import of the same file writes nothing', () async {
    await run(useCases(), plan());
    await settle();
    final before = server.documents(nutritionPlanItemsCollection).length;
    final again = plan(batchId: 'batch-2');
    expect(again.hasRows, isFalse);
    final result = await run(useCases(), again);
    expect(result.status, ImportRunStatus.completed);
    expect(result.written, 0);
    expect(server.documents(nutritionPlanItemsCollection), hasLength(before));
    expect(backend.profileConsents, hasLength(2));
  });

  test('offline it writes nothing and says offline', () async {
    online = false;
    final result = await run(useCases(), plan());
    expect(result.status, ImportRunStatus.offline);
    expect(result.written, 0);
    expect(server.documents(nutritionFoodsCollection), isEmpty);
    expect(backend.profileConsents, isEmpty);
  });

  test('a consent that fails stops before any write', () async {
    backend.failure = const InvalidDataFailure();
    final result = await run(useCases(), plan());
    expect(result.status, ImportRunStatus.failed);
    expect(server.documents(nutritionProfilesCollection), isEmpty);
  });

  test('after a stop the next run continues without duplicates', () async {
    final toRun = plan();
    final stopped = await run(
      useCases(over: _StoppingWriter(writer, failAt: 3), chunk: 40),
      toRun,
    );
    expect(stopped.status, ImportRunStatus.failed);
    expect(stopped.written, 80);
    await settle();
    final partial = server.documents(nutritionPlanItemsCollection).length;
    expect(partial, lessThan(toRun.newItems));
    final rest = plan();
    expect(rest.rowCount, toRun.rowCount - 80);
    final done = await run(useCases(chunk: 40), rest);
    expect(done.status, ImportRunStatus.completed);
    expect(
      server.documents(nutritionPlanItemsCollection),
      hasLength(toRun.newItems),
    );
    expect(server.documents(nutritionFoodsCollection), hasLength(30));
    // The profiles were written in the first chunks: no second consent.
    expect(backend.profileConsents, hasLength(2));
  });

  test(
    'undo soft-deletes the records of the batch by import_batch_id',
    () async {
      final toRun = plan();
      await run(useCases(), toRun);
      await settle();
      final result = await useCases().undo(store.current, toRun.batchIds);
      expect(result.status, ImportRunStatus.completed);
      expect(result.written, toRun.rowCount);
      final items = server.documents(nutritionPlanItemsCollection);
      expect(items.values.every((doc) => doc['deleted_at'] != null), isTrue);
      expect(
        server
            .documents(nutritionProfilesCollection)
            .values
            .every((doc) => doc['deleted_at'] != null),
        isTrue,
      );
      await settle();
      expect(nutritionImportBatches(store.current), isEmpty);
    },
  );

  test('after an undo the same file imports again by restoring', () async {
    final toRun = plan();
    await run(useCases(), toRun);
    await settle();
    await useCases().undo(store.current, toRun.batchIds);
    await settle();
    clock = clock.add(const Duration(days: 1));
    final again = plan(batchId: 'batch-2');
    expect(again.rowCount, toRun.rowCount);
    final result = await run(useCases(), again);
    expect(result.status, ImportRunStatus.completed);
    await settle();
    expect(nutritionImportBatches(store.current).single.batchId, 'batch-1');
    expect(
      server
          .documents(nutritionPlanItemsCollection)
          .values
          .every((doc) => doc['deleted_at'] == null),
      isTrue,
    );
  });

  test('undo offline writes nothing', () async {
    final toRun = plan();
    await run(useCases(), toRun);
    await settle();
    online = false;
    final result = await useCases().undo(store.current, toRun.batchIds);
    expect(result.status, ImportRunStatus.offline);
    expect(
      server
          .documents(nutritionPlanItemsCollection)
          .values
          .every((doc) => doc['deleted_at'] == null),
      isTrue,
    );
  });

  test('a refused undo chunk reports failed', () async {
    final toRun = plan();
    await run(useCases(), toRun);
    await settle();
    final result = await useCases(over: _StoppingWriter(writer, failAt: 1))
        .undo(store.current, toRun.batchIds);
    expect(result.status, ImportRunStatus.failed);
    expect(result.written, 0);
  });

  test(
    'a chunk the server refuses reports failed and does not advance',
    () async {
      final writer = _AnsweringWriter(refuse: true);
      final progress = <int>[];
      final result = await run(
        useCases(over: writer, chunk: 40),
        plan(),
        onProgress: (written, _) => progress.add(written),
      );
      expect(result.status, ImportRunStatus.failed);
      expect(result.written, 0);
      expect(progress, isEmpty);
      expect(writer.calls, 1);
    },
  );

  test('the network lost while a chunk waits reports offline', () async {
    final writer = _AnsweringWriter(refuse: false);
    final running = run(useCases(over: writer, chunk: 40), plan());
    await Future<void>.delayed(const Duration(milliseconds: 30));
    online = false;
    final result = await running;
    expect(result.status, ImportRunStatus.offline);
    expect(result.written, 0);
    expect(writer.calls, 1);
  });
}
