import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/sync/sync_issues.dart';

import '../../support/fake_household_repository.dart';
import '../../support/sync_issues_fixtures.dart';

void main() {
  final at = DateTime.utc(2026, 12, 1, 8);

  test('the issues first, then every change', () async {
    final repository = MemorySyncIssuesRepository();
    final seen = <SyncIssues>[];
    final subscription = repository.watchIssues().listen(seen.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    repository.issues = SyncIssues(rejected: [refusedChange('w1')]);
    await pumpEventQueue();
    expect(seen.map((issues) => issues.rejected.length), [0, 1]);
  });

  test('markSeen, markAnnounced and drop change what they say, and are '
      'recorded', () async {
    final repository = MemorySyncIssuesRepository(
      issues: SyncIssues(
        rejected: [
          refusedChange(
            'w1',
            reason: RejectReason.unknown,
            documentIds: ['t1'],
          ),
          refusedChange(
            'w2',
            reason: RejectReason.olderEdit,
            documentIds: ['t2'],
            rejectedVersionWritten: true,
          ),
        ],
        receipts: [
          editReceipt(
            't3',
            editedAt: at,
            serverUpdatedAt: at.add(const Duration(seconds: 1)),
          ),
        ],
      ),
    );

    await repository.markSeen(testHouseholdId, 't1');
    expect(repository.issues.rejected.first.seen, isTrue);
    // An older edit already in the history goes once seen.
    await repository.markSeen(testHouseholdId, 't2');
    expect(repository.issues.rejected.map((c) => c.writeId), ['w1']);
    await repository.markSeen(testHouseholdId, 't3');
    expect(repository.issues.receipts.single.seen, isTrue);

    await repository.markAnnounced(testHouseholdId, {'w1', 't3'});
    expect(repository.issues.rejected.single.announced, isTrue);
    expect(repository.issues.receipts.single.announced, isTrue);

    await repository.drop(testHouseholdId, 'w1');
    expect(repository.issues.rejected, isEmpty);
    expect(repository.seen, hasLength(3));
    expect(repository.announced, hasLength(1));
    expect(repository.dropped.single.$2, 'w1');
  });
}
