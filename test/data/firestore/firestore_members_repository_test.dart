import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_members_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/invite.dart';

import '../../support/fake_connectivity_service.dart';
import '../../support/fake_error_reporter.dart';

final DateTime _now = DateTime(2026, 11, 24, 10);
final DateTime _made = DateTime(2026, 11, 20, 8);

Map<String, Object?> _invite([Map<String, Object?> extra = const {}]) => {
  'id': 'i1',
  'code': 'ABCDEFGHJKMNPQRSTVWXYZ012345',
  'role': 'editor',
  'created_by': 'owner',
  'created_at': Timestamp.fromDate(_made),
  'server_updated_at': Timestamp.fromDate(_made),
  ...extra,
};

/// The Firestore adapter's pure parts: document parsing, the data of a new
/// invite and waiting for the server. The rules are tested in
/// `test/rules/`, the whole flow in the automation test on the Emulator.
void main() {
  group('inviteFromData', () {
    test('reads a pending invite; the code is not kept', () {
      expect(
        inviteFromData('i1', _invite(), now: _now),
        Invite(id: 'i1', role: HouseholdRole.editor, createdAt: _made),
      );
      expect(
        inviteFromData('i2', _invite({'role': 'viewer'}), now: _now)?.role,
        HouseholdRole.viewer,
      );
    });

    test('reads revoked_at and used_at', () {
      final revoked = DateTime(2026, 11, 21);
      final invite = inviteFromData(
        'i1',
        _invite({
          'revoked_at': Timestamp.fromDate(revoked),
          'used_at': Timestamp.fromDate(revoked),
          'used_by': 'u2',
        }),
        now: _now,
      )!;
      expect(invite.revokedAt, revoked);
      expect(invite.usedAt, revoked);
    });

    test('a server time still on its way reads as now (estimate)', () {
      final invite = inviteFromData(
        'i1',
        _invite({'created_at': null, 'revoked_at': null}),
        now: _now,
      )!;
      expect(invite.createdAt, _now);
      expect(invite.revokedAt, _now);
      expect(invite.isPendingAt(_now), isFalse);
    });

    test('a missing created_at stays unknown', () {
      final data = _invite()..remove('created_at');
      expect(inviteFromData('i1', data, now: _now)?.createdAt, isNull);
    });

    test('leaves out a document with an unknown role or time', () {
      for (final data in [
        _invite({'role': 'owner'}),
        _invite({'role': 'admin'}),
        _invite()..remove('role'),
        _invite({'created_at': 'yesterday'}),
        _invite({'revoked_at': 5}),
        _invite({'used_at': true}),
      ]) {
        expect(inviteFromData('i1', data, now: _now), isNull, reason: '$data');
      }
      expect(inviteFromData('', _invite(), now: _now), isNull);
    });
  });

  group('memberFromData', () {
    test('reads a member with or without a name', () {
      expect(
        memberFromData('u1', {
          'uid': 'u1',
          'role': 'owner',
          'status': 'active',
          'display_name': 'Minh',
        }),
        const HouseholdMember(
          uid: 'u1',
          displayName: 'Minh',
          role: HouseholdRole.owner,
          status: MemberStatus.active,
        ),
      );
      for (final name in [null, '', '  ', 42]) {
        expect(
          memberFromData('u1', {
            'role': 'viewer',
            'status': 'left',
            'display_name': name,
          })?.displayName,
          isNull,
        );
      }
    });

    test('reads the private fund fields; a wrong type counts as not set '
        '(Story 6.3)', () {
      expect(
        memberFromData('u2', {
          'role': 'editor',
          'status': 'active',
          'display_name': 'Lan',
          'membership_id': 'm-lan',
          'accepts_private_transfers': true,
          'private_receiving_currency': 'VND',
        }),
        const HouseholdMember(
          uid: 'u2',
          displayName: 'Lan',
          role: HouseholdRole.editor,
          status: MemberStatus.active,
          membershipId: 'm-lan',
          acceptsPrivateTransfers: true,
          privateReceivingCurrency: 'VND',
        ),
      );
      final wrong = memberFromData('u2', {
        'role': 'editor',
        'status': 'active',
        'membership_id': 7,
        'accepts_private_transfers': 'yes',
        'private_receiving_currency': 1,
      })!;
      expect(wrong.membershipId, isNull);
      expect(wrong.acceptsPrivateTransfers, isFalse);
      expect(wrong.privateReceivingCurrency, isNull);
      final missing = memberFromData('u2', {
        'role': 'editor',
        'status': 'active',
      })!;
      expect(missing.membershipId, isNull);
      expect(missing.acceptsPrivateTransfers, isFalse);
    });

    test('reads past_membership_ids, keeping only non-empty strings in order; '
        'a wrong type counts as empty (Story 6.6)', () {
      HouseholdMember read(Object? past) => memberFromData('u2', {
        'role': 'editor',
        'status': 'active',
        'membership_id': 'm3',
        'past_membership_ids': past,
      })!;
      expect(read(['m1', 'm2']).pastMembershipIds, ['m1', 'm2']);
      expect(read([1, '', 'm1', null]).pastMembershipIds, ['m1']);
      expect(read('x').pastMembershipIds, isEmpty);
      expect(read({'m1': true}).pastMembershipIds, isEmpty);
      expect(read(null).pastMembershipIds, isEmpty);
      expect(
        memberFromData('u2', {
          'role': 'editor',
          'status': 'left',
          'membership_id': 'm2',
          'past_membership_ids': ['m1'],
        }),
        const HouseholdMember(
          uid: 'u2',
          role: HouseholdRole.editor,
          status: MemberStatus.left,
          membershipId: 'm2',
          pastMembershipIds: ['m1'],
        ),
      );
    });

    test('leaves out an unknown role or status', () {
      expect(
        memberFromData('u1', {'role': 'boss', 'status': 'active'}),
        isNull,
      );
      expect(
        memberFromData('u1', {'role': 'editor', 'status': 'gone'}),
        isNull,
      );
      expect(memberFromData('u1', {'status': 'active'}), isNull);
      expect(
        memberFromData('', {'role': 'editor', 'status': 'active'}),
        isNull,
      );
    });
  });

  test('newInviteData holds exactly the six fields of the rules', () {
    final data = newInviteData(
      const NewInvite(
        householdId: 'h1',
        id: 'i1',
        code: 'ABCDEFGHJKMNPQRSTVWXYZ012345',
        role: HouseholdRole.viewer,
        createdBy: 'owner',
      ),
    );
    expect(data.keys.toSet(), {
      'id',
      'code',
      'role',
      'created_by',
      'created_at',
      'server_updated_at',
    });
    expect(data['id'], 'i1');
    expect(data['code'], 'ABCDEFGHJKMNPQRSTVWXYZ012345');
    expect(data['role'], 'viewer');
    expect(data['created_by'], 'owner');
    expect(data['created_at'], isA<FieldValue>());
    expect(data['server_updated_at'], isA<FieldValue>());
    expect(revokeInviteData().keys.toSet(), {
      'revoked_at',
      'server_updated_at',
    });
  });

  group('awaitServerAck', () {
    const timeout = Duration(seconds: 10);

    test('confirmed when the write completes in time', () {
      fakeAsync((async) {
        Result<WriteAck, Failure>? result;
        final write = Completer<void>();
        unawaited(
          awaitServerAck(write.future, timeout).then((r) => result = r),
        );
        async.elapse(const Duration(seconds: 9));
        expect(result, isNull);
        write.complete();
        async.flushMicrotasks();
        expect(result, const Ok<WriteAck, Failure>(WriteAck.confirmed));
      });
    });

    test('queued after the timeout; a late error is not unhandled', () {
      fakeAsync((async) {
        Result<WriteAck, Failure>? result;
        final write = Completer<void>();
        unawaited(
          awaitServerAck(write.future, timeout).then((r) => result = r),
        );
        async.elapse(timeout);
        expect(result, const Ok<WriteAck, Failure>(WriteAck.queued));
        write.completeError(
          FirebaseException(plugin: 'cloud_firestore', code: 'aborted'),
        );
        async.flushMicrotasks();
      });
    });

    Future<(Result<WriteAck, Failure>, List<String>)> failWith(
      Object error,
    ) async {
      final reported = <String>[];
      final result = await awaitServerAck(
        Future<void>.error(error),
        timeout,
        report: reported.add,
      );
      return (result, reported);
    }

    FirebaseException firestoreError(String code) =>
        FirebaseException(plugin: 'cloud_firestore', code: code);

    test(
      'permission-denied: PermissionDeniedFailure, reported by code',
      () async {
        final (result, reported) = await failWith(
          firestoreError('permission-denied'),
        );
        expect(result, const Err<WriteAck, Failure>(PermissionDeniedFailure()));
        expect(reported, ['permission-denied']);
      },
    );

    for (final code in ['unavailable', 'deadline-exceeded']) {
      test('$code: NetworkRequiredFailure, not reported', () async {
        final (result, reported) = await failWith(firestoreError(code));
        expect(result, const Err<WriteAck, Failure>(NetworkRequiredFailure()));
        expect(reported, isEmpty);
      });
    }

    test('another code: SyncRejectedFailure, reported by code', () async {
      final (result, reported) = await failWith(firestoreError('aborted'));
      expect(result, const Err<WriteAck, Failure>(SyncRejectedFailure()));
      expect(reported, ['aborted']);
    });

    test('not a Firebase error: SyncRejectedFailure, reported', () async {
      final (result, reported) = await failWith(StateError('boom'));
      expect(result, const Err<WriteAck, Failure>(SyncRejectedFailure()));
      expect(reported, [InviteWriteFailedError.unexpectedCode]);
    });
  });

  test('the reports carry only a code', () {
    expect(
      const InviteWriteFailedError('aborted').toString(),
      'InviteWriteFailedError(aborted)',
    );
    expect(
      MembersReadFailedError.of(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      ).code,
      'unavailable',
    );
    expect(
      MembersReadFailedError.of(StateError('x')).code,
      MembersReadFailedError.unexpectedCode,
    );
  });

  group('createInvite and revokeInvite on a fake Firestore', () {
    const invite = NewInvite(
      householdId: 'h1',
      id: 'i1',
      code: 'ABCDEFGHJKMNPQRSTVWXYZ012345',
      role: HouseholdRole.editor,
      createdBy: 'owner',
    );

    test('the server confirms in time: Ok, and no revoke is sent', () {
      fakeAsync((async) {
        final firestore = _FakeFirestore();
        final repository = FirestoreMembersRepository(firestore: firestore);
        Result<void, Failure>? result;
        unawaited(repository.createInvite(invite).then((r) => result = r));
        async.elapse(const Duration(seconds: 3));
        firestore.doc('households/h1/invites/i1').setDone.complete();
        async.flushMicrotasks();

        expect(result, const Ok<void, Failure>(null));
        final doc = firestore.docs['households/h1/invites/i1']!;
        expect(doc.sets.single.keys, contains('code'));
        expect(doc.updates, isEmpty);
        async.elapse(const Duration(minutes: 1));
        expect(doc.updates, isEmpty);
      });
    });

    test('no answer in 10 s: the revoke of that invite is queued and it '
        'fails with NetworkRequiredFailure', () {
      fakeAsync((async) {
        final reporter = RecordingErrorReporter();
        final firestore = _FakeFirestore();
        final repository = FirestoreMembersRepository(
          firestore: firestore,
          reporter: reporter,
        );
        Result<void, Failure>? result;
        unawaited(repository.createInvite(invite).then((r) => result = r));
        async.elapse(const Duration(seconds: 9));
        expect(result, isNull);
        expect(firestore.docs['households/h1/invites/i1']!.updates, isEmpty);

        async.elapse(const Duration(seconds: 1));
        expect(result, const Err<void, Failure>(NetworkRequiredFailure()));
        final doc = firestore.docs['households/h1/invites/i1']!;
        expect(doc.updates.single.keys.toSet(), {
          'revoked_at',
          'server_updated_at',
        });
        expect(
          [
            for (final d in firestore.docs.values)
              if (d.sets.isNotEmpty || d.updates.isNotEmpty) d.path,
          ],
          ['households/h1/invites/i1'],
        );

        // The server later refuses the create, so the revoke finds no
        // document: nothing is reported.
        doc.updateDone.completeError(
          FirebaseException(plugin: 'cloud_firestore', code: 'not-found'),
        );
        async.flushMicrotasks();
        expect(reporter.recorded, isEmpty);
      });
    });

    test('a queued revoke failing otherwise is reported by code only', () {
      fakeAsync((async) {
        final reporter = RecordingErrorReporter();
        final firestore = _FakeFirestore();
        final repository = FirestoreMembersRepository(
          firestore: firestore,
          reporter: reporter,
        );
        unawaited(repository.createInvite(invite));
        async.elapse(inviteAckTimeout);
        firestore.docs['households/h1/invites/i1']!.updateDone.completeError(
          FirebaseException(plugin: 'cloud_firestore', code: 'aborted'),
        );
        async.flushMicrotasks();
        expect(reporter.recorded.single.reason, inviteWriteFailedReason);
        expect(
          (reporter.recorded.single.error as InviteWriteFailedError).code,
          'aborted',
        );
      });
    });

    test('revokeInvite updates that invite and waits for the server', () {
      fakeAsync((async) {
        final firestore = _FakeFirestore();
        final repository = FirestoreMembersRepository(firestore: firestore);
        Result<WriteAck, Failure>? result;
        unawaited(
          repository
              .revokeInvite(householdId: 'h1', inviteId: 'i9')
              .then((r) => result = r),
        );
        async.flushMicrotasks();
        final doc = firestore.docs['households/h1/invites/i9']!;
        expect(doc.updates.single.keys.toSet(), {
          'revoked_at',
          'server_updated_at',
        });
        doc.updateDone.complete();
        async.flushMicrotasks();
        expect(result, const Ok<WriteAck, Failure>(WriteAck.confirmed));
      });
    });
  });

  group('watchMembers and watchInvites on a fake Firestore', () {
    test('map each snapshot and leave out documents they cannot read', () {
      fakeAsync((async) {
        final firestore = _FakeFirestore();
        final repository = FirestoreMembersRepository(
          firestore: firestore,
          clock: () => _now,
        );
        final members = <List<HouseholdMember>>[];
        final invites = <List<Invite>>[];
        repository.watchMembers('h1').listen(members.add);
        repository.watchInvites('h1').listen(invites.add);
        async.flushMicrotasks();

        firestore.listeners['households/h1/members']!.add(
          _FakeQuerySnapshot({
            'u1': {'role': 'owner', 'status': 'active', 'display_name': 'A'},
            'u2': {'role': 'boss', 'status': 'active'},
          }),
        );
        firestore.listeners['households/h1/invites']!.add(
          _FakeQuerySnapshot({
            'i1': _invite(),
            'i2': _invite({'role': 'owner'}),
            // A server time still on its way reads as the clock's now.
            'i3': _invite({'id': 'i3', 'created_at': null}),
          }),
        );
        async.flushMicrotasks();

        expect(members.single.map((m) => m.uid), ['u1']);
        expect(invites.single.map((i) => i.id), ['i1', 'i3']);
        expect(invites.single.last.createdAt, _now);
      });
    });

    test('a read error goes on to the listener and is reported by code '
        'only; permission-denied is not reported', () {
      fakeAsync((async) {
        final reporter = RecordingErrorReporter();
        final firestore = _FakeFirestore();
        final repository = FirestoreMembersRepository(
          firestore: firestore,
          reporter: reporter,
        );
        final memberErrors = <Object>[];
        final inviteErrors = <Object>[];
        repository.watchMembers('h1').listen((_) {}, onError: memberErrors.add);
        repository.watchInvites('h1').listen((_) {}, onError: inviteErrors.add);
        async.flushMicrotasks();

        firestore.listeners['households/h1/invites']!.addError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        );
        async.flushMicrotasks();
        expect(inviteErrors, hasLength(1));
        expect(reporter.recorded, isEmpty);

        firestore.listeners['households/h1/members']!.addError(
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        );
        firestore.listeners['households/h1/invites']!.addError(
          StateError('h1'),
        );
        async.flushMicrotasks();
        expect(memberErrors, hasLength(1));
        expect(inviteErrors, hasLength(2));
        expect(reporter.recorded.map((r) => r.reason), [
          readMembersFailedReason,
          readInvitesFailedReason,
        ]);
        expect(
          [
            for (final report in reporter.recorded)
              (report.error as MembersReadFailedError).code,
          ],
          ['unavailable', MembersReadFailedError.unexpectedCode],
        );
        for (final report in reporter.recorded) {
          expect(report.error.toString(), isNot(contains('h1')));
        }
      });
    });
  });

  group('FirestoreMembersRepository without Firebase', () {
    test('the streams fail as stream errors, reported by code only', () async {
      final reporter = RecordingErrorReporter();
      final repository = FirestoreMembersRepository(reporter: reporter);

      await expectLater(
        repository.watchMembers('h1'),
        emitsError(isA<Object>()),
      );
      await expectLater(
        repository.watchInvites('h1'),
        emitsError(isA<Object>()),
      );
      await pumpEventQueue();

      expect(reporter.recorded.map((r) => r.reason), [
        readMembersFailedReason,
        readInvitesFailedReason,
      ]);
      for (final report in reporter.recorded) {
        expect(report.error, isA<MembersReadFailedError>());
        // Firebase is not started: its `no-app` code.
        expect((report.error as MembersReadFailedError).code, 'no-app');
        expect(report.error.toString(), isNot(contains('h1')));
      }
    });

    test(
      'the writes fail with SyncRejectedFailure, reported by code',
      () async {
        final reporter = RecordingErrorReporter();
        final repository = FirestoreMembersRepository(reporter: reporter);

        expect(
          await repository.createInvite(
            const NewInvite(
              householdId: 'h1',
              id: 'i1',
              code: 'ABCDEFGHJKMNPQRSTVWXYZ012345',
              role: HouseholdRole.viewer,
              createdBy: 'owner',
            ),
          ),
          const Err<void, Failure>(SyncRejectedFailure()),
        );
        expect(
          await repository.revokeInvite(householdId: 'h1', inviteId: 'i1'),
          const Err<WriteAck, Failure>(SyncRejectedFailure()),
        );
        await pumpEventQueue();

        expect(reporter.recorded.map((r) => r.reason), [
          inviteWriteFailedReason,
          inviteWriteFailedReason,
        ]);
        for (final report in reporter.recorded) {
          expect(report.error, isA<InviteWriteFailedError>());
          expect(
            report.error.toString(),
            isNot(contains('ABCDEFGHJKMNPQRSTVWXYZ012345')),
          );
          expect(report.error.toString(), isNot(contains('h1')));
        }
      },
    );
  });

  group('offline (Story 2.8)', () {
    const invite = NewInvite(
      householdId: 'h1',
      id: 'i1',
      code: 'ABCDEFGHJKMNPQRSTVWXYZ012345',
      role: HouseholdRole.editor,
      createdBy: 'owner',
    );

    test(
      'createInvite fails at once with the network and writes nothing',
      () async {
        final reporter = RecordingErrorReporter();
        final firestore = _FakeFirestore();
        final repository = FirestoreMembersRepository(
          firestore: firestore,
          reporter: reporter,
          connectivity: FakeConnectivityService.offline(),
        );

        expect(
          await repository.createInvite(invite),
          const Err<void, Failure>(NetworkRequiredFailure()),
        );
        await pumpEventQueue();

        expect(firestore.docs, isEmpty);
        expect(reporter.recorded, isEmpty);
      },
    );

    test(
      'revokeInvite writes, does not wait, and answers queued at once',
      () async {
        final reporter = RecordingErrorReporter();
        final firestore = _FakeFirestore();
        final repository = FirestoreMembersRepository(
          firestore: firestore,
          reporter: reporter,
          connectivity: FakeConnectivityService.offline(),
        );

        // The write never completes (no connection), yet the answer comes.
        expect(
          await repository.revokeInvite(householdId: 'h1', inviteId: 'i9'),
          const Ok<WriteAck, Failure>(WriteAck.queued),
        );
        final doc = firestore.docs['households/h1/invites/i9']!;
        expect(doc.updates.single.keys.toSet(), {
          'revoked_at',
          'server_updated_at',
        });

        // Refused later by the rules: nothing to report.
        doc.updateDone.completeError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        );
        await pumpEventQueue();
        expect(reporter.recorded, isEmpty);
      },
    );

    test('the member Commands fail at once with the network, call nothing '
        'and report nothing', () async {
      final reporter = RecordingErrorReporter();
      final functions = _FakeFunctions(_FakeCallable(null));
      final connectivity = FakeConnectivityService.offline();
      final repository = FirestoreMembersRepository(
        functions: functions,
        reporter: reporter,
        isWeb: false,
        connectivity: connectivity,
      );
      const failed = Err<void, Failure>(NetworkRequiredFailure());

      expect(
        await repository.changeRole(
          householdId: 'h1',
          memberUid: 'uid-lan',
          role: HouseholdRole.viewer,
        ),
        failed,
      );
      expect(
        await repository.transferOwnership(
          householdId: 'h1',
          memberUid: 'uid-lan',
        ),
        failed,
      );
      expect(
        await repository.removeMember(householdId: 'h1', memberUid: 'uid-lan'),
        failed,
      );
      expect(await repository.leaveHousehold('h1'), failed);
      expect(await repository.deleteHousehold('h1'), failed);
      await pumpEventQueue();

      expect(connectivity.checks, 5);
      expect(functions.names, isEmpty);
      expect(functions.callable.payloads, isEmpty);
      expect(reporter.recorded, isEmpty);
    });

    test('online, everything goes as before', () async {
      final functions = _FakeFunctions(_FakeCallable(null));
      final firestore = _FakeFirestore();
      final repository = FirestoreMembersRepository(
        firestore: firestore,
        functions: functions,
        isWeb: false,
        connectivity: FakeConnectivityService(),
      );

      expect(
        await repository.leaveHousehold('h1'),
        const Ok<void, Failure>(null),
      );
      expect(functions.names, [leaveHouseholdCommand]);
      final created = repository.createInvite(invite);
      await pumpEventQueue();
      firestore.doc('households/h1/invites/i1').setDone.complete();
      expect(await created, const Ok<void, Failure>(null));
      final revoked = repository.revokeInvite(
        householdId: 'h1',
        inviteId: 'i1',
      );
      await pumpEventQueue();
      firestore.doc('households/h1/invites/i1').updateDone.complete();
      expect(await revoked, const Ok<WriteAck, Failure>(WriteAck.confirmed));
    });
  });

  group('member Commands', () {
    const householdId = '019a0000-0000-7000-8000-000000000001';

    test('the payloads are exactly what the Commands take', () {
      expect(
        changeRolePayload(
          householdId: householdId,
          memberUid: 'uid-lan',
          role: HouseholdRole.viewer,
        ),
        {
          'household_id': householdId,
          'member_uid': 'uid-lan',
          'role': 'viewer',
        },
      );
      expect(
        changeRolePayload(
          householdId: householdId,
          memberUid: 'uid-lan',
          role: HouseholdRole.editor,
        )['role'],
        'editor',
      );
      expect(
        transferOwnershipPayload(
          householdId: householdId,
          memberUid: 'uid-lan',
        ),
        {'household_id': householdId, 'member_uid': 'uid-lan'},
      );
      expect(
        removeMemberPayload(householdId: householdId, memberUid: 'uid-lan'),
        {'household_id': householdId, 'member_uid': 'uid-lan'},
      );
      expect(leaveHouseholdPayload(householdId), {'household_id': householdId});
      expect(deleteHouseholdPayload(householdId), {
        'household_id': householdId,
      });
    });

    test('deleteHouseholdFailureFromCode: unauthenticated is a sign-in too '
        'old, the rest as the other member Commands', () {
      expect(
        deleteHouseholdFailureFromCode('unauthenticated'),
        const RecentSignInRequiredFailure(),
      );
      for (final code in [
        'unavailable',
        'permission-denied',
        'not-found',
        'failed-precondition',
        'internal',
      ]) {
        expect(
          deleteHouseholdFailureFromCode(code),
          memberCommandFailureFromCode(code),
          reason: code,
        );
      }
    });

    test('deleteHousehold waits as long as the Command may run', () async {
      final functions = _FakeFunctions(_FakeCallable(null));
      final repository = FirestoreMembersRepository(
        functions: functions,
        isWeb: false,
      );

      await repository.deleteHousehold(householdId);

      expect(functions.names, [deleteHouseholdCommand]);
      expect(functions.options.single?.timeout, deleteHouseholdTimeout);
      expect(deleteHouseholdTimeout, const Duration(seconds: 600));
    });

    test('deleteHousehold: unauthenticated asks to sign in again and is not '
        'reported', () async {
      final reporter = RecordingErrorReporter();
      final repository = FirestoreMembersRepository(
        reporter: reporter,
        functions: _FakeFunctions(
          _FakeCallable(
            _functionsError('unauthenticated', 'Sign in again to continue.'),
          ),
        ),
        isWeb: false,
      );

      expect(
        await repository.deleteHousehold(householdId),
        const Err<void, Failure>(RecentSignInRequiredFailure()),
      );
      await pumpEventQueue();
      expect(reporter.recorded, isEmpty);
    });

    test('memberCommandFailureFromCode maps every code', () {
      for (final code in ['unavailable', 'deadline-exceeded']) {
        expect(
          memberCommandFailureFromCode(code),
          const NetworkRequiredFailure(),
        );
      }
      expect(
        memberCommandFailureFromCode('permission-denied'),
        const PermissionDeniedFailure(),
      );
      expect(
        memberCommandFailureFromCode('not-found'),
        const NotFoundFailure(),
      );
      expect(
        memberCommandFailureFromCode('failed-precondition'),
        const ConflictFailure(),
      );
      for (final code in ['invalid-argument', 'internal', 'unauthenticated']) {
        expect(memberCommandFailureFromCode(code), const SyncRejectedFailure());
      }
    });

    /// Calls [command] on a repository whose every callable answers
    /// [error] (success when `null`), on web when [isWeb].
    Future<(Result<void, Failure>, RecordingErrorReporter, _FakeFunctions)>
    callWith(
      Future<Result<void, Failure>> Function(FirestoreMembersRepository)
      command,
      Object? error, {
      bool isWeb = false,
    }) async {
      final reporter = RecordingErrorReporter();
      final functions = _FakeFunctions(_FakeCallable(error));
      final repository = FirestoreMembersRepository(
        reporter: reporter,
        functions: functions,
        isWeb: isWeb,
      );
      final result = await command(repository);
      await pumpEventQueue();
      return (result, reporter, functions);
    }

    Future<Result<void, Failure>> changeRole(FirestoreMembersRepository r) =>
        r.changeRole(
          householdId: householdId,
          memberUid: 'uid-lan',
          role: HouseholdRole.viewer,
        );

    Future<Result<void, Failure>> transfer(FirestoreMembersRepository r) =>
        r.transferOwnership(householdId: householdId, memberUid: 'uid-lan');

    Future<Result<void, Failure>> remove(FirestoreMembersRepository r) =>
        r.removeMember(householdId: householdId, memberUid: 'uid-lan');

    Future<Result<void, Failure>> leave(FirestoreMembersRepository r) =>
        r.leaveHousehold(householdId);

    Future<Result<void, Failure>> delete(FirestoreMembersRepository r) =>
        r.deleteHousehold(householdId);

    for (final (name, command, call, payload) in [
      (
        changeRoleCommand,
        changeRole,
        'changeRole',
        changeRolePayload(
          householdId: householdId,
          memberUid: 'uid-lan',
          role: HouseholdRole.viewer,
        ),
      ),
      (
        transferOwnershipCommand,
        transfer,
        'transferOwnership',
        transferOwnershipPayload(
          householdId: householdId,
          memberUid: 'uid-lan',
        ),
      ),
      (
        removeMemberCommand,
        remove,
        'removeMember',
        removeMemberPayload(householdId: householdId, memberUid: 'uid-lan'),
      ),
      (
        leaveHouseholdCommand,
        leave,
        'leaveHousehold',
        leaveHouseholdPayload(householdId),
      ),
      (
        deleteHouseholdCommand,
        delete,
        'deleteHousehold',
        deleteHouseholdPayload(householdId),
      ),
    ]) {
      group(call, () {
        test('success calls $name with the payload, reports nothing', () async {
          final (result, reporter, functions) = await callWith(command, null);

          expect(result, const Ok<void, Failure>(null));
          expect(functions.names, [name]);
          expect(functions.callable.payloads.single, payload);
          expect(reporter.recorded, isEmpty);
        });

        for (final code in ['unavailable', 'deadline-exceeded']) {
          test('$code needs the network and is not reported', () async {
            final (result, reporter, _) = await callWith(
              command,
              _functionsError(code, code.toUpperCase()),
            );

            expect(result, const Err<void, Failure>(NetworkRequiredFailure()));
            expect(reporter.recorded, isEmpty);
          });
        }

        test('on web, internal/internal is the SDK being offline: network, '
            'not reported', () async {
          final (result, reporter, _) = await callWith(
            command,
            _functionsError('internal', 'internal'),
            isWeb: true,
          );

          expect(result, const Err<void, Failure>(NetworkRequiredFailure()));
          expect(reporter.recorded, isEmpty);
        });

        test('internal/internal off the web is a rejected call', () async {
          final (result, reporter, _) = await callWith(
            command,
            _functionsError('internal', 'internal'),
          );

          expect(result, const Err<void, Failure>(SyncRejectedFailure()));
          expect(reporter.recorded, hasLength(1));
        });

        for (final (code, failure) in const [
          ('permission-denied', PermissionDeniedFailure()),
          ('not-found', NotFoundFailure()),
          ('failed-precondition', ConflictFailure()),
          ('invalid-argument', SyncRejectedFailure()),
          ('internal', SyncRejectedFailure()),
        ]) {
          test('$code is ${failure.name}, reported with the command and '
              'the code only', () async {
            final (result, reporter, _) = await callWith(
              command,
              _functionsError(code, 'Member Lan of Nhà Minh: $code'),
            );

            expect(result, Err<void, Failure>(failure));
            final report = reporter.recorded.single;
            expect(report.error, isA<MemberCommandFailedError>());
            expect(report.reason, memberCommandFailedReason);
            expect('${report.error}', 'MemberCommandFailedError($name, $code)');
            final error = report.error as MemberCommandFailedError;
            expect(error.command, name);
            expect(error.code, code);
            final text = '${report.error} ${report.reason}';
            for (final secret in ['Lan', 'Minh', 'uid-lan', householdId]) {
              expect(text, isNot(contains(secret)));
            }
          });
        }

        test('an error that is not from Firebase is rejected and reported as '
            'unexpected', () async {
          final (result, reporter, _) = await callWith(
            command,
            StateError('boom uid-lan'),
          );

          expect(result, const Err<void, Failure>(SyncRejectedFailure()));
          final error =
              reporter.recorded.single.error as MemberCommandFailedError;
          expect(error.code, MemberCommandFailedError.unexpectedCode);
          expect(error.command, name);
        });

        test('a reporter that throws never breaks the call', () async {
          final repository = FirestoreMembersRepository(
            reporter: _ThrowingReporter(),
            functions: _FakeFunctions(
              _FakeCallable(_functionsError('internal', 'Internal error.')),
            ),
            isWeb: false,
          );

          expect(
            await command(repository),
            const Err<void, Failure>(SyncRejectedFailure()),
          );
          await pumpEventQueue();
        });
      });
    }
  });
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
/// A document whose `set` and `update` wait for [setDone] and
/// [updateDone]; keeps every write.
class _FakeDoc extends Fake implements DocumentReference<Map<String, dynamic>> {
  new(this.store, this.path);

  final _FakeFirestore store;

  @override
  final String path;

  final List<Map<String, dynamic>> sets = [];
  final List<Map<Object, Object?>> updates = [];
  final Completer<void> setDone = Completer<void>();
  final Completer<void> updateDone = Completer<void>();

  @override
  CollectionReference<Map<String, dynamic>> collection(String name) =>
      _FakeCollection(store, '$path/$name');

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) {
    sets.add(data);
    return setDone.future;
  }

  @override
  Future<void> update(Map<Object, Object?> data) {
    updates.add(data);
    return updateDone.future;
  }
}

// Sealed too, see above.
// ignore: subtype_of_sealed_class
class _FakeCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  new(this.store, this.path);

  final _FakeFirestore store;

  @override
  final String path;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? id]) =>
      store.doc('$path/$id');

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => store.listeners
      .putIfAbsent(
        path,
        StreamController<QuerySnapshot<Map<String, dynamic>>>.new,
      )
      .stream;
}

class _FakeQuerySnapshot extends Fake
    implements QuerySnapshot<Map<String, dynamic>> {
  new(Map<String, Map<String, dynamic>> data)
    : docs = [for (final entry in data.entries) _FakeQueryDoc(entry)];

  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
}

// Sealed too, see above.
// ignore: subtype_of_sealed_class
class _FakeQueryDoc extends Fake
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  new(this._entry);

  final MapEntry<String, Map<String, dynamic>> _entry;

  @override
  String get id => _entry.key;

  @override
  Map<String, dynamic> data() => _entry.value;
}

/// A [FirebaseFirestore] that hands out [_FakeDoc]s, one per path, and one
/// snapshot stream per collection path ([listeners]).
class _FakeFirestore extends Fake implements FirebaseFirestore {
  final Map<String, _FakeDoc> docs = {};
  final Map<String, StreamController<QuerySnapshot<Map<String, dynamic>>>>
  listeners = {};

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _FakeCollection(this, path);

  @override
  _FakeDoc doc(String path) =>
      docs.putIfAbsent(path, () => _FakeDoc(this, path));
}

/// A callable that fails with [error] (succeeds when `null`) and keeps
/// every payload.
class _FakeCallable extends Fake implements HttpsCallable {
  new(this.error);

  final Object? error;
  final List<Object?> payloads = [];

  @override
  Future<HttpsCallableResult<T>> call<T>([Object? parameters]) {
    payloads.add(parameters);
    final failure = error;
    if (failure != null) return Future.error(failure);
    return Future.value(_FakeResult<T>());
  }
}

class _FakeResult<T> extends Fake implements HttpsCallableResult<T>;

/// [FirebaseFunctions] whose every callable is [callable].
class _FakeFunctions extends Fake implements FirebaseFunctions {
  new(this.callable);

  final _FakeCallable callable;
  final List<String> names = [];

  /// The options of every callable, in order.
  final List<HttpsCallableOptions?> options = [];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    names.add(name);
    this.options.add(options);
    return callable;
  }
}

/// An error reporter whose every report fails.
class _ThrowingReporter extends RecordingErrorReporter {
  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  }) => Future.error(StateError('reporter down'));
}

FirebaseFunctionsException _functionsError(String code, String message) =>
    FirebaseFunctionsException(code: code, message: message);
