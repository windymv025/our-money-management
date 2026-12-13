import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/events/event_excel.dart';
import 'package:our_money/domain/import_export/import_undo.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show bookSnapshotProvider;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_import_providers.g.dart';

/// The imports into one event, with value equality so a ledger change that
/// leaves them as they were rebuilds nothing.
@immutable
final class EventImportBatches {
  /// Creates the list.
  new(List<ImportBatchSummary> batches) : batches = List.unmodifiable(batches);

  /// The imports, the newest first.
  final List<ImportBatchSummary> batches;

  @override
  bool operator ==(Object other) =>
      other is EventImportBatches && listEquals(other.batches, batches);

  @override
  int get hashCode => Object.hashAll(batches);

  @override
  String toString() => 'EventImportBatches(${batches.length})';
}

/// The imports into event [eventId] that still have live records.
@riverpod
EventImportBatches eventImportBatches(Ref ref, String eventId) =>
    EventImportBatches(
      importBatchesOf(ref.watch(bookSnapshotProvider), eventId: eventId),
    );

/// The import with ID [batchId] into event [eventId], or `null` when it has no
/// live record.
@riverpod
ImportBatchSummary? eventImportBatch(Ref ref, String eventId, String batchId) =>
    ref.watch(
      eventImportBatchesProvider(eventId).select(
        (list) => list.batches.where((b) => b.batchId == batchId).firstOrNull,
      ),
    );

/// The existing items a name of the file can be mapped to (ID and name).
@immutable
final class EventImportOptions {
  /// Creates the options.
  new({
    required List<(String, String)> accounts,
    required List<(String, String)> categories,
    required List<(String, String)> subcategories,
  }) : accounts = List.unmodifiable(accounts),
       categories = List.unmodifiable(categories),
       subcategories = List.unmodifiable(subcategories);

  /// The accounts the member may use.
  final List<(String, String)> accounts;

  /// The expense categories.
  final List<(String, String)> categories;

  /// The expense subcategories.
  final List<(String, String)> subcategories;

  @override
  bool operator ==(Object other) =>
      other is EventImportOptions &&
      listEquals(other.accounts, accounts) &&
      listEquals(other.categories, categories) &&
      listEquals(other.subcategories, subcategories);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(accounts),
    Object.hashAll(categories),
    Object.hashAll(subcategories),
  );

  @override
  String toString() => 'EventImportOptions';
}

/// The choices of the mapping rows of the preview, worked out once per ledger
/// change.
@riverpod
EventImportOptions eventImportOptions(Ref ref) {
  final snapshot = ref.watch(bookSnapshotProvider);
  List<(String, String)> categories({required bool top}) => [
    for (final category in snapshot.categories)
      if (category.deletedAt == null &&
          category.kind == CategoryKind.expense &&
          (category.parentId == null) == top)
        (category.id, category.name),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return EventImportOptions(
    accounts: [
      for (final account in usableAccountsOf(snapshot))
        (account.id, account.name),
    ],
    categories: categories(top: true),
    subcategories: categories(top: false),
  );
}
