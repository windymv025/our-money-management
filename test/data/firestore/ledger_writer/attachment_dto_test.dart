import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/attachment_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

import '../../../support/ledger_fixtures.dart';

WriteStamp _stamp() => WriteStamp(
  writeOp: WriteOp.create,
  writeId: 'w1',
  editedAt: fixedMoment,
  updatedBy: 'u1',
);

Map<String, Object?> _stored({Map<String, Object?> extra = const {}}) =>
    AttachmentDto.fromAttachment(
      attachment('a1'),
      stamp: _stamp(),
      createdBy: 'u1',
      createdAt: fixedMoment,
    ).toMap()..addAll(extra);

void main() {
  test('writes the fields of the document and no name or note', () {
    final map = _stored();
    expect(map['id'], 'a1');
    expect(map['transaction_id'], 'T');
    expect(map['status'], 'pending_upload');
    expect(map['path'], 'households/h1/attachments/a1.jpg');
    expect(map['source_path'], isNull);
    expect(map['created_by'], 'u1');
    expect(map['created_at'], fixedMoment);
    expect(map['write_id'], 'w1');
    expect(map.keys.toSet().difference({...AttachmentFields.all}), isEmpty);
  });

  test('leaves created_by and created_at out unless it creates', () {
    final map = AttachmentDto.fromAttachment(
      attachment('a1'),
      stamp: _stamp(),
    ).toMap();
    expect(map.containsKey(LedgerFields.createdBy), isFalse);
    expect(map.containsKey(LedgerFields.createdAt), isFalse);
  });

  test('reads a stored document back into the attachment', () {
    final dto = AttachmentDto.fromMap(_stored())
        .fold((dto) => dto, (_) => fail('unreadable'));
    final photo = dto.toAttachment('m1');
    expect(photo.id, 'a1');
    expect(photo.transactionId, 'T');
    expect(photo.status, AttachmentStatus.pendingUpload);
    expect(photo.membershipId, 'm1');
    expect(photo.createdBy, 'u1');
    expect(photo.editedAt, fixedMoment);
    expect(dto.toAttachment(null).membershipId, isNull);
  });

  test('reads a moving photo with its source', () {
    final map = AttachmentDto.fromAttachment(
      attachment(
        'a1',
        status: AttachmentStatus.pendingMove,
        sourcePath: 'old.jpg',
      ),
      stamp: _stamp(),
    ).toMap()..[LedgerFields.createdAt] = fixedMoment;
    final photo = AttachmentDto.fromMap(map)
        .fold((dto) => dto, (_) => fail('unreadable'))
        .toAttachment(null);
    expect(photo.status, AttachmentStatus.pendingMove);
    expect(photo.sourcePath, 'old.jpg');
  });

  test('keeps fields it does not know and writes them back', () {
    final dto = AttachmentDto.fromMap(_stored(extra: {'future': 7}));
    expect(dto.fold((dto) => dto, (_) => fail('unreadable')).extra, {
      'future': 7,
    });
    expect(
      dto.fold((dto) => dto, (_) => fail('unreadable')).toMap()['future'],
      7,
    );
  });

  test('refuses a missing field, an unknown status and a source that does '
      'not fit the status', () {
    expect(AttachmentDto.fromMap({..._stored()}..remove('path')).isErr, isTrue);
    expect(
      AttachmentDto.fromMap(_stored(extra: {'status': 'bogus'})).isErr,
      isTrue,
    );
    expect(
      AttachmentDto.fromMap(_stored(extra: {'status': 'pending_move'})).isErr,
      isTrue,
    );
    expect(
      AttachmentDto.fromMap(_stored(extra: {'source_path': 'x.jpg'})).isErr,
      isTrue,
    );
    expect(AttachmentDto.fromMap({'id': 'a1'}).isErr, isTrue);
  });
}
