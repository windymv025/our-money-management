import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/attachments/attachment_edit.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  group('AttachmentStatus', () {
    test('reads the three wire names and refuses any other', () {
      expect(
        AttachmentStatus.fromWire('pending_upload'),
        AttachmentStatus.pendingUpload,
      );
      expect(AttachmentStatus.fromWire('uploaded'), AttachmentStatus.uploaded);
      expect(
        AttachmentStatus.fromWire('pending_move'),
        AttachmentStatus.pendingMove,
      );
      expect(AttachmentStatus.fromWire('done'), isNull);
      expect(AttachmentStatus.fromWire(null), isNull);
    });
  });

  group('attachmentStoragePath', () {
    test('is in the shared book or in the private zone of a membership', () {
      expect(
        attachmentStoragePath('h1', null, 'a1'),
        'households/h1/attachments/a1.jpg',
      );
      expect(
        attachmentStoragePath('h1', 'm1', 'a1'),
        'households/h1/private/m1/attachments/a1.jpg',
      );
    });
  });

  group('validateAttachment', () {
    test('takes a photo with a safe ID and transaction', () {
      expect(validateAttachment(attachment('a1')).isOk, isTrue);
    });

    test('refuses an empty or path-like ID or transaction', () {
      for (final bad in [
        attachment(''),
        attachment('a/b'),
        attachment('a1', transactionId: ''),
        attachment('a1', transactionId: 'x/y'),
      ]) {
        expect(
          validateAttachment(bad),
          const Err<Attachment, Failure>(InvalidDataFailure()),
        );
      }
    });

    test('needs a source exactly while the photo is moving', () {
      expect(
        validateAttachment(
          attachment('a1', status: AttachmentStatus.pendingMove),
        ).isErr,
        isTrue,
      );
      expect(
        validateAttachment(
          attachment(
            'a1',
            status: AttachmentStatus.pendingMove,
            sourcePath: 'x',
          ),
        ).isOk,
        isTrue,
      );
      expect(
        validateAttachment(attachment('a1', sourcePath: 'x')).isErr,
        isTrue,
      );
    });
  });

  group('Attachment', () {
    test('copyWith changes what it is given and can clear the optional '
        'fields', () {
      final moving = attachment(
        'a1',
        status: AttachmentStatus.pendingMove,
        sourcePath: 'from.jpg',
        deletedAt: fixedMoment,
      );
      final done = moving.copyWith(
        status: AttachmentStatus.uploaded,
        clearSourcePath: true,
        clearDeletedAt: true,
      );
      expect(done.status, AttachmentStatus.uploaded);
      expect(done.sourcePath, isNull);
      expect(done.deletedAt, isNull);
      expect(done.isDeleted, isFalse);
      expect(moving.isDeleted, isTrue);
      expect(done.id, moving.id);
      expect(done.path, moving.path);
      final zoned = moving.copyWith(membershipId: 'm1', setZone: true);
      expect(zoned.membershipId, 'm1');
      expect(moving.copyWith(setZone: true).membershipId, isNull);
      expect(done == done.copyWith(), isTrue);
    });
  });

  group('LedgerSnapshot.attachmentsOf', () {
    test('lists the live photos of a transaction, oldest first', () {
      final snapshot = LedgerSnapshot(
        attachments: [
          attachment('b'),
          attachment('a'),
          attachment('c', deletedAt: fixedMoment),
          attachment('d', transactionId: 'other'),
        ],
      );
      expect([for (final p in snapshot.attachmentsOf('T')) p.id], ['a', 'b']);
      expect(snapshot.attachmentsOf('none'), isEmpty);
      expect(snapshot.attachment('c')!.isDeleted, isTrue);
      expect(snapshot.attachments, hasLength(4));
    });
  });

  group('attachmentChangesOf', () {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    test('is empty for no edit', () {
      expect(
        attachmentChangesOf(LedgerSnapshot(), 'T', AttachmentEdit.none),
        isEmpty,
      );
      expect(AttachmentEdit.none.isEmpty, isTrue);
    });

    test('creates a pending_upload photo for each new ID and deletes each '
        'removed one', () {
      final stored = attachment('old', status: AttachmentStatus.uploaded);
      final changes = attachmentChangesOf(
        LedgerSnapshot(attachments: [stored]),
        'T',
        AttachmentEdit(newIds: const ['n1', 'n2'], removed: [stored]),
      );
      expect(changes.map((c) => (c.op, c.id)).toList(), [
        (WriteOp.create, 'n1'),
        (WriteOp.create, 'n2'),
        (WriteOp.delete, 'old'),
      ]);
      final created = changes.first.after;
      expect(created.transactionId, 'T');
      expect(created.status, AttachmentStatus.pendingUpload);
      expect(created.sourcePath, isNull);
      expect(created.editedAt, epoch);
    });

    test('a move carries every live photo that is not removed: a new '
        'pending_move one from its path and the old one deleted', () {
      final uploaded = attachment('u', status: AttachmentStatus.uploaded);
      final removed = attachment('r', status: AttachmentStatus.uploaded);
      final deleted = attachment('d', deletedAt: fixedMoment);
      final ids = ['new-1', 'new-2'].iterator;
      String next() {
        ids.moveNext();
        return ids.current;
      }

      final changes = attachmentChangesOf(
        LedgerSnapshot(attachments: [uploaded, removed, deleted]),
        'T',
        AttachmentEdit(removed: [removed]),
        moves: true,
        newId: next,
      );
      expect(changes.map((c) => (c.op, c.id)).toList(), [
        (WriteOp.delete, 'r'),
        (WriteOp.create, 'new-1'),
        (WriteOp.delete, 'u'),
      ]);
      final moved = changes[1].after;
      expect(moved.status, AttachmentStatus.pendingMove);
      expect(moved.sourcePath, uploaded.path);
    });

    test('a photo whose own move did not finish keeps its first source', () {
      final moving = attachment(
        'm',
        status: AttachmentStatus.pendingMove,
        sourcePath: 'first.jpg',
      );
      final changes = attachmentChangesOf(
        LedgerSnapshot(attachments: [moving]),
        'T',
        AttachmentEdit.none,
        moves: true,
        newId: () => 'n',
      );
      expect(changes.first.after.sourcePath, 'first.jpg');
    });

    test('a photo that is only waiting for its upload moves from its own '
        'path', () {
      final waiting = attachment('w');
      final changes = attachmentChangesOf(
        LedgerSnapshot(attachments: [waiting]),
        'T',
        AttachmentEdit.none,
        moves: true,
        newId: () => 'n',
      );
      expect(changes.first.after.sourcePath, waiting.path);
    });
  });
}
