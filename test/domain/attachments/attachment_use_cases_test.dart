import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/attachments/attachment_edit.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

/// The transaction use cases on a memory backend with a shared wallet and
/// bank, and a private fund of the user.
final class _Env {
  new() {
    for (final item in [
      account('vi', type: AccountType.cash),
      account('bank'),
      account(
        'fund',
        type: AccountType.fund,
        visibility: const AccountVisibility.private('m1'),
      ),
    ]) {
      if (item.visibility is SharedVisibility) {
        seedAccount(server, item, householdId: 'h1');
      } else {
        seedPrivateAccount(server, item, householdId: 'h1', membershipId: 'm1');
      }
    }
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    var count = 0;
    useCases = TransactionUseCases(
      OptimisticLedgerWriter(
        backend.writer(_scope, (id) => store.current.snapshot.account(id)),
        store,
      ),
      newId: () => 'id${++count}',
      membershipId: 'm1',
      uid: 'u1',
    );
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final TransactionUseCases useCases;

  LedgerSnapshot get snapshot => store.current.snapshot;

  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  final LedgerSnapshot lookups = LedgerSnapshot(
    accounts: [
      account('vi', type: AccountType.cash),
      account('bank'),
      account(
        'fund',
        type: AccountType.fund,
        visibility: const AccountVisibility.private('m1'),
      ),
    ],
    categories: [category('food', name: 'Ăn uống')],
  );

  TransactionDraft draft({
    String account = 'vi',
    AttachmentEdit attachments = AttachmentEdit.none,
    String note = '',
  }) => TransactionDraft(
    kind: TransactionKind.expense,
    amount: vnd(5000),
    categoryId: 'food',
    accountId: account,
    occurredOn: fixedDay,
    occurredAt: fixedMoment,
    note: note,
    attachments: attachments,
  );

  Map<String, Object?>? shared(String id) =>
      server.document('households/h1/attachments/$id');

  Map<String, Object?>? inZone(String id) =>
      server.document('households/h1/private/m1/attachments/$id');
}

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await env.loaded();
  });

  tearDown(() async {
    await env.store.dispose();
  });

  Future<Transaction> record(TransactionDraft draft) async {
    final result = await env.useCases.record(
      snapshot: env.lookups,
      draft: draft,
    );
    return (result as Ok<Transaction, Object?>).value;
  }

  test('recording an expense with photos writes the photos pending_upload in '
      'the same batch, in its zone', () async {
    final tx = await record(
      env.draft(attachments: const AttachmentEdit(newIds: ['p1', 'p2'])),
    );
    for (final id in ['p1', 'p2']) {
      final doc = env.shared(id)!;
      expect(doc['transaction_id'], tx.id);
      expect(doc['status'], 'pending_upload');
      expect(doc['path'], 'households/h1/attachments/$id.jpg');
      expect(doc['created_by'], 'u1');
    }
    final txDoc = env.server.document('households/h1/transactions/${tx.id}')!;
    expect(env.shared('p1')!['write_id'], txDoc['write_id']);
    expect(
      [for (final photo in env.snapshot.attachmentsOf(tx.id)) photo.id],
      ['p1', 'p2'],
    );
  });

  test('an expense on a private fund keeps its photos in the private zone '
      'with the path of that zone', () async {
    final tx = await record(
      env.draft(
        account: 'fund',
        attachments: const AttachmentEdit(newIds: ['p1']),
      ),
    );
    expect(env.shared('p1'), isNull);
    final doc = env.inZone('p1')!;
    expect(doc['transaction_id'], tx.id);
    expect(doc['path'], 'households/h1/private/m1/attachments/p1.jpg');
    expect(env.snapshot.attachmentsOf(tx.id).single.membershipId, 'm1');
  });

  test('a transfer takes photos too', () async {
    final result = await env.useCases.recordTransfer(
      snapshot: env.lookups,
      draft: TransferDraft(
        amount: vnd(1000),
        fromAccountId: 'vi',
        to: const AccountRef.owned('bank'),
        occurredOn: fixedDay,
        occurredAt: fixedMoment,
        attachments: const AttachmentEdit(newIds: ['p1']),
      ),
    );
    final id = (result as Ok<Transfer, Object?>).value.id;
    expect(env.shared('p1')!['transaction_id'], id);
  });

  test('an edit adds a photo and removes another; the transaction document '
      'is the only other one written', () async {
    final tx = await record(
      env.draft(attachments: const AttachmentEdit(newIds: ['p1'])),
    );
    final first = env.snapshot.attachment('p1')!;
    final result = await env.useCases.update(
      snapshot: env.snapshot,
      before: env.snapshot.transaction(tx.id)!,
      draft: env.draft(
        note: 'sửa',
        attachments: AttachmentEdit(newIds: const ['p2'], removed: [first]),
      ),
    );
    expect(result.isOk, isTrue);
    expect(env.shared('p1')!['deleted_at'], isNotNull);
    expect(env.shared('p2')!['status'], 'pending_upload');
    expect(
      [for (final photo in env.snapshot.attachmentsOf(tx.id)) photo.id],
      ['p2'],
    );
  });

  test(
    'an edit that moves the transaction into a private fund carries its '
    'photos: new pending_move documents in the zone, the old ones deleted',
    () async {
      final tx = await record(
        env.draft(attachments: const AttachmentEdit(newIds: ['p1'])),
      );
      final result = await env.useCases.update(
        snapshot: env.snapshot,
        before: env.snapshot.transaction(tx.id)!,
        draft: env.draft(account: 'fund'),
      );
      expect(result.isOk, isTrue, reason: '$result');
      expect(env.shared('p1')!['deleted_at'], isNotNull);
      final moved = env.snapshot.attachmentsOf(tx.id).single;
      expect(moved.id, isNot('p1'));
      expect(moved.status, AttachmentStatus.pendingMove);
      expect(moved.membershipId, 'm1');
      expect(moved.sourcePath, 'households/h1/attachments/p1.jpg');
      final doc = env.inZone(moved.id)!;
      expect(doc['status'], 'pending_move');
      expect(doc['source_path'], 'households/h1/attachments/p1.jpg');
      expect(
        doc['path'],
        'households/h1/private/m1/attachments/${moved.id}.jpg',
      );
    },
  );

  test('without photos nothing about photos is written', () async {
    await record(env.draft());
    expect(
      env.server.paths.where((path) => path.contains('/attachments/')),
      isEmpty,
    );
  });
}
