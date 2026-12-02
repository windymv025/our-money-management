import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final DateTime _t0 = DateTime.utc(2026, 12, 1, 8);

RejectionFacts _facts({
  bool canWrite = true,
  int minWriteSchema = 1,
  int batchSchema = 1,
  bool targetDeleted = false,
  Duration ahead = Duration.zero,
  Duration? serverEditedLater,
  bool isUpdate = true,
}) => RejectionFacts(
  canWrite: canWrite,
  minWriteSchema: minWriteSchema,
  batchSchema: batchSchema,
  targetDeleted: targetDeleted,
  batchEditedAt: _t0.add(ahead),
  serverNow: _t0,
  serverEditedAt: serverEditedLater == null
      ? null
      : _t0.add(ahead).add(serverEditedLater),
  isUpdate: isUpdate,
);

RejectedChange _rejected(
  String writeId, {
  RejectReason? reason,
  List<String> documentIds = const ['t1'],
  DateTime? editedAt,
  bool seen = false,
  bool announced = false,
  String householdId = 'h1',
}) => RejectedChange(
  writeId: writeId,
  householdId: householdId,
  reason: reason,
  editedAt: editedAt ?? _t0,
  rejectedAt: _t0,
  changeCount: documentIds.length,
  documentIds: documentIds,
  transactions: const [],
  seen: seen,
  announced: announced,
);

/// A transaction last edited by [by] at [at].
Transaction _edited(String id, {required String by, required DateTime at}) =>
    expense(id, amount: vnd(1000)).copyWith(updatedBy: by, editedAt: at);

void main() {
  group('classifyRejection', () {
    test('each reason on its own', () {
      expect(
        classifyRejection(_facts(canWrite: false)),
        RejectReason.lostPermission,
      );
      expect(
        classifyRejection(_facts(minWriteSchema: 2)),
        RejectReason.oldSchema,
      );
      expect(
        classifyRejection(_facts(targetDeleted: true)),
        RejectReason.deleted,
      );
      expect(
        classifyRejection(_facts(ahead: const Duration(minutes: 10))),
        RejectReason.clockSkew,
      );
      expect(
        classifyRejection(
          _facts(serverEditedLater: const Duration(seconds: 5)),
        ),
        RejectReason.olderEdit,
      );
      expect(classifyRejection(_facts()), RejectReason.unknown);
    });

    test('in order when several hold', () {
      expect(
        classifyRejection(
          _facts(
            canWrite: false,
            minWriteSchema: 2,
            targetDeleted: true,
            ahead: const Duration(minutes: 10),
            serverEditedLater: Duration.zero,
          ),
        ),
        RejectReason.lostPermission,
      );
      expect(
        classifyRejection(
          _facts(
            minWriteSchema: 2,
            targetDeleted: true,
            ahead: const Duration(minutes: 10),
          ),
        ),
        RejectReason.oldSchema,
      );
      expect(
        classifyRejection(
          _facts(
            targetDeleted: true,
            ahead: const Duration(minutes: 10),
            serverEditedLater: Duration.zero,
          ),
        ),
        RejectReason.deleted,
      );
      expect(
        classifyRejection(
          _facts(
            ahead: const Duration(minutes: 10),
            serverEditedLater: Duration.zero,
          ),
        ),
        RejectReason.clockSkew,
      );
    });

    test('the 5 minute edge: at the limit is not skew', () {
      expect(
        classifyRejection(_facts(ahead: clockSkewLimit)),
        RejectReason.unknown,
      );
      expect(
        classifyRejection(
          _facts(ahead: clockSkewLimit + const Duration(milliseconds: 1)),
        ),
        RejectReason.clockSkew,
      );
    });

    test(
      'an older edit needs an update and a server edit at least as late',
      () {
        expect(
          classifyRejection(_facts(serverEditedLater: Duration.zero)),
          RejectReason.olderEdit,
        );
        expect(
          classifyRejection(
            _facts(serverEditedLater: const Duration(milliseconds: -1)),
          ),
          RejectReason.unknown,
        );
        expect(
          classifyRejection(
            _facts(serverEditedLater: Duration.zero, isUpdate: false),
          ),
          RejectReason.unknown,
        );
      },
    );

    test('a restore of a deleted document is never "deleted"', () {
      // The caller leaves a restore out of targetDeleted.
      expect(classifyRejection(_facts(isUpdate: false)), RejectReason.unknown);
    });

    test('RejectReason.fromName reads every name back', () {
      for (final reason in RejectReason.values) {
        expect(RejectReason.fromName(reason.name), reason);
      }
      expect(RejectReason.fromName('other'), isNull);
    });
  });

  group('syncReview', () {
    final mineAt = _t0;
    final serverAt = _t0.add(const Duration(minutes: 3));

    EditReceipt receipt(
      String id, {
      DateTime? editedAt,
      DateTime? serverUpdatedAt,
      bool seen = false,
      bool announced = false,
      bool noServerTime = false,
    }) => EditReceipt(
      householdId: 'h1',
      documentId: id,
      editedAt: editedAt ?? mineAt,
      serverUpdatedAt: noServerTime ? null : (serverUpdatedAt ?? serverAt),
      seen: seen,
      announced: announced,
    );

    test('overwritten: another member edited between my edit and when the '
        'server stored it', () {
      final snapshot = LedgerSnapshot(
        transactions: [
          _edited('t1', by: 'lan', at: mineAt.add(const Duration(minutes: 1))),
        ],
      );
      final review = syncReview(
        SyncIssues(receipts: [receipt('t1')]),
        snapshot,
        'minh',
      );

      expect(review.overwrittenIds, ['t1']);
      expect(review.lostIds, {'t1'});
      expect(review.overwrittenEdits, {'t1': mineAt});
      expect(review.count, 1);
      expect(review.toAnnounce, [
        const SyncAnnouncement(key: 't1', overwritten: true),
      ]);
    });

    test('not overwritten: outside the window, by me, no server time', () {
      final later = LedgerSnapshot(
        transactions: [
          _edited(
            't1',
            by: 'lan',
            at: serverAt.add(const Duration(minutes: 1)),
          ),
        ],
      );
      expect(
        syncReview(SyncIssues(receipts: [receipt('t1')]), later, 'minh').count,
        0,
      );
      final before = LedgerSnapshot(
        transactions: [
          _edited(
            't1',
            by: 'lan',
            at: mineAt.subtract(const Duration(minutes: 1)),
          ),
        ],
      );
      expect(
        syncReview(SyncIssues(receipts: [receipt('t1')]), before, 'minh').count,
        0,
      );
      final mine = LedgerSnapshot(
        transactions: [
          _edited('t1', by: 'minh', at: mineAt.add(const Duration(minutes: 1))),
        ],
      );
      expect(
        syncReview(SyncIssues(receipts: [receipt('t1')]), mine, 'minh').count,
        0,
      );
      final within = LedgerSnapshot(
        transactions: [
          _edited('t1', by: 'lan', at: mineAt.add(const Duration(minutes: 1))),
        ],
      );
      expect(
        syncReview(
          SyncIssues(receipts: [receipt('t1', noServerTime: true)]),
          within,
          'minh',
        ).count,
        0,
      );
    });

    test('not counted: a transaction that does not show, or the fee of a '
        'transfer the snapshot has', () {
      final lanAt = mineAt.add(const Duration(minutes: 1));
      final deleted = _edited(
        't1',
        by: 'lan',
        at: lanAt,
      ).copyWith(deletedAt: lanAt);
      final moved = transfer('tr', amount: vnd(1000));
      final paid = fee(
        'fee',
        transferId: 'tr',
        amount: vnd(10),
      ).copyWith(updatedBy: 'lan', editedAt: lanAt);
      final orphan = fee(
        'fee2',
        transferId: 'gone',
        amount: vnd(10),
      ).copyWith(updatedBy: 'lan', editedAt: lanAt);
      final review = syncReview(
        SyncIssues(receipts: [receipt('t1'), receipt('fee'), receipt('fee2')]),
        LedgerSnapshot(transactions: [deleted, moved, paid, orphan]),
        'minh',
      );
      expect(review.overwrittenIds, ['fee2']);
      expect(review.count, 1);
    });

    test('only my latest receipt of a document counts', () {
      final snapshot = LedgerSnapshot(
        transactions: [
          _edited('t1', by: 'lan', at: mineAt.add(const Duration(minutes: 1))),
        ],
      );
      final review = syncReview(
        SyncIssues(
          receipts: [
            receipt('t1'),
            // A later edit of mine, taken after Lan's.
            receipt(
              't1',
              editedAt: mineAt.add(const Duration(minutes: 2)),
              serverUpdatedAt: mineAt.add(const Duration(minutes: 4)),
            ),
          ],
        ),
        snapshot,
        'minh',
      );
      expect(review.count, 0);
    });

    test('overwritten and seen: kept for the history, not counted', () {
      final snapshot = LedgerSnapshot(
        transactions: [
          _edited('t1', by: 'lan', at: mineAt.add(const Duration(minutes: 1))),
        ],
      );
      final review = syncReview(
        SyncIssues(receipts: [receipt('t1', seen: true)]),
        snapshot,
        'minh',
      );
      expect(review.overwrittenIds, isEmpty);
      expect(review.lostIds, isEmpty);
      expect(review.overwrittenEdits, {'t1': mineAt});
      expect(review.toAnnounce, isEmpty);
      expect(review.count, 0);
    });

    test('refused batches: an older edit not seen is lost, the others are '
        'refused rows; every batch counts', () {
      final review = syncReview(
        SyncIssues(
          rejected: [
            _rejected('w1', reason: RejectReason.olderEdit),
            _rejected(
              'w2',
              reason: RejectReason.olderEdit,
              documentIds: ['t2'],
              seen: true,
              editedAt: _t0.add(const Duration(minutes: 1)),
            ),
            _rejected(
              'w3',
              reason: RejectReason.clockSkew,
              documentIds: ['t3', 'fee3'],
              editedAt: _t0.add(const Duration(minutes: 2)),
            ),
            _rejected(
              'w4',
              documentIds: ['t4'],
              editedAt: _t0.add(const Duration(minutes: 3)),
            ),
          ],
        ),
        LedgerSnapshot(),
        'minh',
      );

      expect(review.lostIds, {'t1'});
      expect(review.rejectedIds, {
        't3': RejectReason.clockSkew,
        'fee3': RejectReason.clockSkew,
        't4': null,
      });
      expect(review.rejected.map((c) => c.writeId), ['w4', 'w3', 'w2', 'w1']);
      expect(review.count, 4);
      // A batch without a reason yet is not told.
      expect(review.toAnnounce.map((a) => a.key), ['w1', 'w2', 'w3']);
    });

    test('a document refused twice keeps the reason of its latest '
        'refusal', () {
      final review = syncReview(
        SyncIssues(
          rejected: [
            _rejected(
              'w1',
              reason: RejectReason.lostPermission,
              documentIds: ['t1'],
            ),
            _rejected(
              'w2',
              reason: RejectReason.clockSkew,
              documentIds: ['t1'],
              editedAt: _t0.add(const Duration(minutes: 1)),
            ),
          ],
        ),
        LedgerSnapshot(),
        'minh',
      );

      expect(review.rejectedIds, {'t1': RejectReason.clockSkew});
    });

    test('a batch told already is not told again', () {
      final review = syncReview(
        SyncIssues(
          rejected: [
            _rejected('w1', reason: RejectReason.unknown, announced: true),
          ],
        ),
        LedgerSnapshot(),
        'minh',
      );
      expect(review.toAnnounce, isEmpty);
      expect(review.count, 1);
    });

    test('SyncIssues.of keeps one household', () {
      final issues = SyncIssues(
        rejected: [
          _rejected('w1'),
          _rejected('w2', householdId: 'h2'),
        ],
        receipts: [receipt('t1')],
      );
      expect(issues.of('h2').rejected.map((c) => c.writeId), ['w2']);
      expect(issues.of('h2').receipts, isEmpty);
      expect(issues.rejectedCountOf('h1'), 1);
    });

    test('otherCount: the changes that are not transactions', () {
      final change = RejectedChange(
        writeId: 'w',
        householdId: 'h1',
        editedAt: _t0,
        rejectedAt: _t0,
        changeCount: 3,
        documentIds: const ['a', 't'],
        transactions: [expense('t', amount: vnd(1))],
      );
      expect(change.otherCount, 2);
    });
  });
}
