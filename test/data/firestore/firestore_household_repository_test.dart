import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/data/firestore/firestore_household_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/join_household.dart';
import 'package:our_money/domain/settings/user_settings.dart';

import '../../support/fake_connectivity_service.dart';
import '../../support/fake_error_reporter.dart';

/// A callable that fails with [error] and keeps every payload.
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

/// A callable that answers [data] and keeps every payload.
class _AnsweringCallable extends _FakeCallable {
  new(this.data) : super(null);

  final Object? data;

  @override
  Future<HttpsCallableResult<T>> call<T>([Object? parameters]) {
    payloads.add(parameters);
    return Future.value(_DataResult<T>(data as T));
  }
}

class _DataResult<T> extends Fake implements HttpsCallableResult<T> {
  new(this.data);

  @override
  final T data;
}

/// [FirebaseFunctions] whose every callable is [callable].
class _FakeFunctions extends Fake implements FirebaseFunctions {
  new(this.callable);

  final _FakeCallable callable;
  final List<String> names = [];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    names.add(name);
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

FirebaseFunctionsException _functionsError(
  String code,
  String message, {
  Object? details,
}) =>
    FirebaseFunctionsException(code: code, message: message, details: details);

const String _code = 'ABCDEFGH23456789JKMNPQRSTVWX';

Map<String, Object?> _answer({
  String status = 'invited',
  String role = 'editor',
}) => {
  'status': status,
  'household_id': 'h1',
  'household_name': 'Nhà Minh',
  'role': role,
};

final CreateHouseholdRequest _request = CreateHouseholdRequest(
  householdId: '019a0000-0000-7000-8000-000000000001',
  name: ' Nhà Minh ',
  periodStartDay: 5,
  mainCurrency: 'VND',
  language: AppLanguage.vi,
);

Map<String, Object?> _member({String status = 'active'}) => {
  'uid': 'u1',
  'role': 'owner',
  'status': status,
  'membership_id': 'm1',
};

/// The parts of the Firestore adapter that need no Firebase: error codes,
/// the request data and the mapping of the member documents. The Command
/// itself is tested in `functions/test/`, the rules in `test/rules/`, and
/// the whole flow in the automation test on the Emulator.
void main() {
  group('householdFailureFromCode', () {
    test('a missing connection needs the network and is not reported', () {
      for (final code in commandNetworkErrorCodes) {
        expect(
          householdFailureFromCode(code),
          const NetworkRequiredFailure(),
          reason: code,
        );
        expect(isReportedHouseholdCode(code), isFalse, reason: code);
      }
    });

    test('already-exists is a conflict, invalid-argument invalid data; '
        'both are reported', () {
      expect(
        householdFailureFromCode('already-exists'),
        const ConflictFailure(),
      );
      expect(
        householdFailureFromCode('invalid-argument'),
        const InvalidDataFailure(),
      );
      expect(isReportedHouseholdCode('already-exists'), isTrue);
      expect(isReportedHouseholdCode('invalid-argument'), isTrue);
    });

    test('anything else is rejected and reported', () {
      for (final code in [
        'internal',
        'unauthenticated',
        'permission-denied',
        'failed-precondition',
        'unknown',
      ]) {
        expect(
          householdFailureFromCode(code),
          const SyncRejectedFailure(),
          reason: code,
        );
        expect(isReportedHouseholdCode(code), isTrue, reason: code);
      }
    });
  });

  test('the payload has the snake_case keys of the Command, name trimmed', () {
    expect(createHouseholdPayload(_request), {
      'household_id': '019a0000-0000-7000-8000-000000000001',
      'name': 'Nhà Minh',
      'period_start_day': 5,
      'main_currency': 'VND',
      'locale': 'vi',
    });
    expect(
      createHouseholdPayload(
        CreateHouseholdRequest(
          householdId: 'h2',
          name: 'Home',
          periodStartDay: 1,
          mainCurrency: 'EUR',
          language: AppLanguage.en,
        ),
      )['locale'],
      'en',
    );
  });

  group('withCreatedTime', () {
    test('turns the created_at Timestamp into a DateTime', () {
      final at = DateTime.utc(2026, 12, 1, 8);
      final data = withCreatedTime({
        'name': 'Home',
        'created_at': Timestamp.fromDate(at),
      });
      expect((data!['created_at']! as DateTime).isAtSameMomentAs(at), isTrue);
      expect(data?['name'], 'Home');
    });

    test('a missing or pending created_at stays as it is', () {
      expect(
        withCreatedTime({'name': 'Home'})?.containsKey('created_at'),
        false,
      );
      expect(withCreatedTime({'created_at': null})?['created_at'], isNull);
      expect(withCreatedTime(null), isNull);
    });
  });

  group('householdIdOfMemberPath', () {
    test('reads the household of households/{hid}/members/{uid}', () {
      expect(householdIdOfMemberPath('households/h1/members/u1'), 'h1');
    });

    test('any other path gives null', () {
      for (final path in [
        'households/h1',
        'households/h1/members',
        'other/h1/members/u1',
        'households/h1/other/u1',
        'households//members/u1',
        'households/h1/members/u1/x/y',
        'a/households/h1/members/u1',
      ]) {
        expect(householdIdOfMemberPath(path), isNull, reason: path);
      }
    });
  });

  group('membershipsFromQuery', () {
    test('an empty answer from the cache alone is not given', () {
      expect(membershipsFromQuery(const [], isFromCache: true), isNull);
    });

    test("the server's empty answer is given", () {
      expect(membershipsFromQuery(const [], isFromCache: false), isEmpty);
    });

    test('memberships from the cache are given at once', () {
      final memberships = membershipsFromQuery([
        (path: 'households/h1/members/u1', data: _member()),
      ], isFromCache: true);
      expect(memberships, [
        const HouseholdMembership(
          householdId: 'h1',
          uid: 'u1',
          role: HouseholdRole.owner,
          status: MemberStatus.active,
          membershipId: 'm1',
        ),
      ]);
    });

    test('keeps ended memberships and drops what does not look right', () {
      final memberships = membershipsFromQuery([
        (path: 'households/h1/members/u1', data: _member()),
        (path: 'households/h2/members/u1', data: _member(status: 'left')),
        (path: 'households/h3/members/u1', data: const {'uid': 'u1'}),
        (path: 'elsewhere/h4/members/u1', data: _member()),
      ], isFromCache: false)!;
      expect(memberships.map((m) => m.householdId), ['h1', 'h2']);
      expect(memberships[1].status, MemberStatus.left);
    });

    test('reads household_deleted_at, the tombstone of deleteHousehold '
        '(Story 5.3)', () {
      final memberships = membershipsFromQuery([
        (
          path: 'households/h1/members/u1',
          data: {..._member(), 'household_deleted_at': Timestamp(1, 0)},
        ),
        (path: 'households/h2/members/u1', data: _member()),
      ], isFromCache: false)!;
      expect(memberships.map((m) => m.householdDeleted), [true, false]);
      expect(memberships[0].isActive, isFalse);
      expect(memberships[1].isActive, isTrue);
    });
  });

  group('create', () {
    Future<(Result<void, Failure>, RecordingErrorReporter, _FakeFunctions)>
    createWith(Object? error, {bool isWeb = false}) async {
      final reporter = RecordingErrorReporter();
      final functions = _FakeFunctions(_FakeCallable(error));
      final repository = FirestoreHouseholdRepository(
        reporter: reporter,
        functions: functions,
        isWeb: isWeb,
      );
      final result = await repository.create(_request);
      await pumpEventQueue();
      return (result, reporter, functions);
    }

    test('success calls createHousehold with the payload', () async {
      final (result, reporter, functions) = await createWith(null);

      expect(result, const Ok<void, Failure>(null));
      expect(functions.names, [createHouseholdCommand]);
      expect(
        functions.callable.payloads.single,
        createHouseholdPayload(_request),
      );
      expect(reporter.recorded, isEmpty);
    });

    test('unavailable needs the network and is not reported', () async {
      final (result, reporter, _) = await createWith(
        _functionsError('unavailable', 'UNAVAILABLE'),
      );

      expect(result, const Err<void, Failure>(NetworkRequiredFailure()));
      expect(reporter.recorded, isEmpty);
    });

    test('on web, internal/internal is the SDK being offline: network, '
        'not reported', () async {
      final (result, reporter, _) = await createWith(
        _functionsError('internal', 'internal'),
        isWeb: true,
      );

      expect(result, const Err<void, Failure>(NetworkRequiredFailure()));
      expect(reporter.recorded, isEmpty);
    });

    test('already-exists is a conflict, reported with only its code', () async {
      final (result, reporter, _) = await createWith(
        _functionsError('already-exists', 'Household Nhà Minh exists.'),
      );

      expect(result, const Err<void, Failure>(ConflictFailure()));
      final report = reporter.recorded.single;
      expect(report.error, isA<CreateHouseholdFailedError>());
      expect('${report.error}', 'CreateHouseholdFailedError(already-exists)');
      expect(report.reason, createHouseholdFailedReason);
      expect('${report.error} ${report.reason}', isNot(contains('Minh')));
    });

    test('invalid-argument is invalid data, reported', () async {
      final (result, reporter, _) = await createWith(
        _functionsError('invalid-argument', 'Invalid household request.'),
      );

      expect(result, const Err<void, Failure>(InvalidDataFailure()));
      expect(
        (reporter.recorded.single.error as CreateHouseholdFailedError).code,
        'invalid-argument',
      );
    });

    test('an internal error is rejected and reported once', () async {
      final (result, reporter, _) = await createWith(
        _functionsError('internal', 'Internal error.'),
      );

      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
      expect(
        (reporter.recorded.single.error as CreateHouseholdFailedError).code,
        'internal',
      );
    });

    test('an error that is not from Firebase is rejected and reported as '
        'unexpected', () async {
      final (result, reporter, _) = await createWith(StateError('boom'));

      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
      expect(
        (reporter.recorded.single.error as CreateHouseholdFailedError).code,
        CreateHouseholdFailedError.unexpectedCode,
      );
    });

    test('a reporter that throws never breaks creating', () async {
      final repository = FirestoreHouseholdRepository(
        reporter: _ThrowingReporter(),
        functions: _FakeFunctions(
          _FakeCallable(_functionsError('internal', 'Internal error.')),
        ),
        isWeb: false,
      );

      final result = await repository.create(_request);
      await pumpEventQueue();

      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
    });
  });

  group('offline (Story 2.8)', () {
    test('create, checkInvite and redeemInvite fail at once with the '
        'network, call nothing and report nothing', () async {
      final reporter = RecordingErrorReporter();
      final functions = _FakeFunctions(_AnsweringCallable(_answer()));
      final connectivity = FakeConnectivityService.offline();
      final repository = FirestoreHouseholdRepository(
        reporter: reporter,
        functions: functions,
        isWeb: false,
        connectivity: connectivity,
      );

      expect(
        await repository.create(_request),
        const Err<void, Failure>(NetworkRequiredFailure()),
      );
      expect(
        await repository.checkInvite(_code),
        const Err<JoinAnswer, Failure>(NetworkRequiredFailure()),
      );
      expect(
        await repository.redeemInvite(_code),
        const Err<JoinAnswer, Failure>(NetworkRequiredFailure()),
      );
      await pumpEventQueue();

      expect(connectivity.checks, 3);
      expect(functions.names, isEmpty);
      expect(functions.callable.payloads, isEmpty);
      expect(reporter.recorded, isEmpty);
    });

    test('online, the Commands are called as before', () async {
      final functions = _FakeFunctions(_AnsweringCallable(_answer()));
      final repository = FirestoreHouseholdRepository(
        functions: functions,
        isWeb: false,
        connectivity: FakeConnectivityService(),
      );

      expect(await repository.create(_request), isA<Ok<void, Failure>>());
      expect(
        await repository.checkInvite(_code),
        isA<Ok<JoinAnswer, Failure>>(),
      );
      expect(functions.names, [createHouseholdCommand, redeemInviteCommand]);
    });
  });

  group('redeemInvite', () {
    test('the payload is exactly the code and join', () {
      expect(redeemInvitePayload(_code, join: false), {
        'code': _code,
        'join': false,
      });
      expect(redeemInvitePayload(_code, join: true), {
        'code': _code,
        'join': true,
      });
    });

    group('joinAnswerFrom', () {
      test('reads the three statuses and the roles', () {
        expect(
          joinAnswerFrom(_answer()),
          const JoinAnswer(
            status: JoinStatus.invited,
            householdId: 'h1',
            householdName: 'Nhà Minh',
            role: HouseholdRole.editor,
          ),
        );
        expect(
          joinAnswerFrom(_answer(status: 'joined', role: 'viewer'))?.status,
          JoinStatus.joined,
        );
        expect(
          joinAnswerFrom(_answer(status: 'already_member', role: 'owner'))
              ?.role,
          HouseholdRole.owner,
        );
        // As the Android SDK gives it.
        expect(
          joinAnswerFrom(Map<Object?, Object?>.of(_answer()))?.householdId,
          'h1',
        );
      });

      test('anything else is null', () {
        for (final data in <Object?>[
          null,
          'invited',
          const <String, Object?>{},
          {..._answer(), 'extra': 1},
          {..._answer()}..remove('role'),
          _answer(status: 'unknown'),
          _answer(role: 'admin'),
          {..._answer(), 'household_id': ''},
          {..._answer(), 'household_name': ''},
          {..._answer(), 'household_name': 7},
          {..._answer(), 'household_id': null},
        ]) {
          expect(joinAnswerFrom(data), isNull, reason: '$data');
        }
      });
    });

    group('redeemFailureFrom', () {
      test('a missing connection needs the network', () {
        for (final code in commandNetworkErrorCodes) {
          expect(
            redeemFailureFrom(code, null),
            const NetworkRequiredFailure(),
            reason: code,
          );
        }
      });

      test('not-found and invalid-argument are a wrong code', () {
        expect(redeemFailureFrom('not-found', null), const NotFoundFailure());
        expect(
          redeemFailureFrom('invalid-argument', null),
          const NotFoundFailure(),
        );
      });

      test('failed-precondition tells the reason', () {
        expect(
          redeemFailureFrom('failed-precondition', {'reason': 'expired'}),
          const InviteExpiredFailure(),
        );
        expect(
          redeemFailureFrom('failed-precondition', {'reason': 'used'}),
          const InviteUsedFailure(),
        );
        expect(
          redeemFailureFrom(
            'failed-precondition',
            Map<Object?, Object?>.of({'reason': 'revoked'}),
          ),
          const InviteRevokedFailure(),
        );
        for (final details in <Object?>[
          null,
          'used',
          {'reason': 'other'},
          {'why': 'used'},
        ]) {
          expect(
            redeemFailureFrom('failed-precondition', details),
            const SyncRejectedFailure(),
            reason: '$details',
          );
        }
      });

      test('resource-exhausted is too many attempts', () {
        expect(
          redeemFailureFrom('resource-exhausted', null),
          const TooManyAttemptsFailure(),
        );
      });

      test('anything else is rejected', () {
        for (final code in [
          'internal',
          'unauthenticated',
          'permission-denied',
          'already-exists',
          'unknown',
        ]) {
          expect(
            redeemFailureFrom(code, null),
            const SyncRejectedFailure(),
            reason: code,
          );
        }
      });
    });

    Future<
      (Result<JoinAnswer, Failure>, RecordingErrorReporter, _FakeFunctions)
    >
    redeemWith(
      _FakeCallable callable, {
      required bool join,
      bool isWeb = false,
    }) async {
      final reporter = RecordingErrorReporter();
      final functions = _FakeFunctions(callable);
      final repository = FirestoreHouseholdRepository(
        reporter: reporter,
        functions: functions,
        isWeb: isWeb,
      );
      final result = join
          ? await repository.redeemInvite(_code)
          : await repository.checkInvite(_code);
      await pumpEventQueue();
      return (result, reporter, functions);
    }

    test('checkInvite calls redeemInvite with join false', () async {
      final (result, reporter, functions) = await redeemWith(
        _AnsweringCallable(_answer()),
        join: false,
      );

      expect(result, Ok<JoinAnswer, Failure>(joinAnswerFrom(_answer())!));
      expect(functions.names, [redeemInviteCommand]);
      expect(functions.callable.payloads.single, {
        'code': _code,
        'join': false,
      });
      expect(reporter.recorded, isEmpty);
    });

    test('redeemInvite calls it with join true', () async {
      final (result, _, functions) = await redeemWith(
        _AnsweringCallable(_answer(status: 'joined')),
        join: true,
      );

      expect(
        result,
        isA<Ok<JoinAnswer, Failure>>().having(
          (ok) => ok.value.status,
          'status',
          JoinStatus.joined,
        ),
      );
      expect(functions.callable.payloads.single, {'code': _code, 'join': true});
    });

    test('an answer of the wrong shape is rejected and reported', () async {
      final (result, reporter, _) = await redeemWith(
        _AnsweringCallable({..._answer(), 'extra': true}),
        join: true,
      );

      expect(result, const Err<JoinAnswer, Failure>(SyncRejectedFailure()));
      final report = reporter.recorded.single;
      expect(
        '${report.error}',
        'RedeemInviteFailedError(${RedeemInviteFailedError.badAnswerCode})',
      );
      expect(report.reason, redeemInviteFailedReason);
    });

    test('a refused invite gives its failure and is not reported', () async {
      for (final (error, failure) in <(Object, Failure)>[
        (
          _functionsError('unavailable', 'UNAVAILABLE'),
          const NetworkRequiredFailure(),
        ),
        (
          _functionsError('not-found', 'Invite not found.'),
          const NotFoundFailure(),
        ),
        (
          _functionsError(
            'failed-precondition',
            'The invite cannot be used.',
            details: {'reason': 'revoked'},
          ),
          const InviteRevokedFailure(),
        ),
        (
          _functionsError('resource-exhausted', 'Too many wrong invite codes.'),
          const TooManyAttemptsFailure(),
        ),
      ]) {
        final (result, reporter, _) = await redeemWith(
          _FakeCallable(error),
          join: true,
        );
        expect(result, Err<JoinAnswer, Failure>(failure), reason: '$error');
        expect(reporter.recorded, isEmpty, reason: '$error');
      }
    });

    test('invalid-argument shows as a wrong code but is reported with its '
        'code only', () async {
      final (result, reporter, _) = await redeemWith(
        _FakeCallable(
          _functionsError('invalid-argument', 'Invalid invite request.'),
        ),
        join: false,
      );

      expect(result, const Err<JoinAnswer, Failure>(NotFoundFailure()));
      final report = reporter.recorded.single;
      expect('${report.error}', 'RedeemInviteFailedError(invalid-argument)');
      expect(report.reason, redeemInviteFailedReason);
      expect('${report.error} ${report.reason}', isNot(contains(_code)));
    });

    test('on web, internal/internal is the SDK being offline', () async {
      final (result, reporter, _) = await redeemWith(
        _FakeCallable(_functionsError('internal', 'internal')),
        join: false,
        isWeb: true,
      );

      expect(result, const Err<JoinAnswer, Failure>(NetworkRequiredFailure()));
      expect(reporter.recorded, isEmpty);
    });

    test(
      'an unexpected code is rejected and reported with the code only',
      () async {
        final (result, reporter, _) = await redeemWith(
          _FakeCallable(
            _functionsError(
              'internal',
              'Internal error $_code Nhà Minh',
              details: {'code': _code},
            ),
          ),
          join: true,
        );

        expect(result, const Err<JoinAnswer, Failure>(SyncRejectedFailure()));
        final report = reporter.recorded.single;
        expect('${report.error}', 'RedeemInviteFailedError(internal)');
        expect('${report.error} ${report.reason}', isNot(contains(_code)));
        expect('${report.error} ${report.reason}', isNot(contains('Minh')));
      },
    );

    test(
      'an error that is not from Firebase is reported as unexpected',
      () async {
        final (result, reporter, _) = await redeemWith(
          _FakeCallable(StateError('boom')),
          join: false,
        );

        expect(result, const Err<JoinAnswer, Failure>(SyncRejectedFailure()));
        expect(
          (reporter.recorded.single.error as RedeemInviteFailedError).code,
          RedeemInviteFailedError.unexpectedCode,
        );
      },
    );
  });

  group('membershipsFromSnapshots', () {
    late StreamController<MembersSnapshot> snapshots;
    late List<List<HouseholdMembership>> values;
    late List<Object> errors;
    late StreamSubscription<List<HouseholdMembership>> subscription;

    MembersSnapshot snapshot(
      List<MemberDocument> docs, {
      required bool isFromCache,
    }) => (docs: docs, isFromCache: isFromCache);

    const doc = (
      path: 'households/h1/members/u1',
      data: {
        'uid': 'u1',
        'role': 'owner',
        'status': 'active',
        'membership_id': 'm1',
      },
    );

    setUp(() {
      snapshots = StreamController<MembersSnapshot>();
      values = [];
      errors = [];
      subscription = membershipsFromSnapshots(snapshots.stream)
          .listen(values.add, onError: errors.add);
    });

    tearDown(() => subscription.cancel());

    test('an empty cache answer gives nothing; the server answer after it '
        'gives its list', () async {
      snapshots.add(snapshot(const [], isFromCache: true));
      await pumpEventQueue();
      expect(values, isEmpty);

      snapshots.add(snapshot(const [doc], isFromCache: false));
      await pumpEventQueue();
      expect(values, hasLength(1));
      expect(values.single.single.householdId, 'h1');
      expect(values.single.single.status, MemberStatus.active);
    });

    test("the server's empty answer is given", () async {
      snapshots.add(snapshot(const [], isFromCache: false));
      await pumpEventQueue();
      expect(values, [isEmpty]);
    });

    test('a list equal to the last one is not given again', () async {
      snapshots
        ..add(snapshot(const [doc], isFromCache: true))
        ..add(snapshot(const [doc], isFromCache: false));
      await pumpEventQueue();
      expect(values, hasLength(1));

      snapshots.add(snapshot(const [], isFromCache: false));
      await pumpEventQueue();
      expect(values, hasLength(2));
      expect(values.last, isEmpty);
    });

    test('an error is passed on', () async {
      final error = StateError('failed-precondition');
      snapshots.addError(error);
      await pumpEventQueue();
      expect(errors, [same(error)]);
      expect(values, isEmpty);
    });
  });

  group('combineHouseholdDocuments', () {
    late _Sources sources;
    late List<CurrentHousehold?> values;
    late List<Object> errors;
    late StreamSubscription<CurrentHousehold?> subscription;

    setUp(() {
      sources = _Sources();
      values = [];
      errors = [];
      subscription = sources.combined().listen(values.add, onError: errors.add);
    });

    tearDown(() => subscription.cancel());

    test('gives nothing until all five documents answered', () async {
      sources.household.add(_householdDoc);
      sources.member.add(_member());
      sources.period.add({'start_day': 5});
      sources.currency.add({'main_currency': 'USD'});
      await pumpEventQueue();
      expect(values, isEmpty);

      sources.display.add(null);
      await pumpEventQueue();
      expect(values, [
        const CurrentHousehold(
          id: 'h1',
          name: 'Nhà Minh',
          role: HouseholdRole.owner,
          periodStartDay: 5,
          mainCurrency: 'USD',
        ),
      ]);
    });

    test('a document that does not exist counts as an answer', () async {
      sources.household.add(_householdDoc);
      sources.member.add(_member());
      sources.period.add(null);
      sources.currency.add(null);
      sources.display.add(null);
      await pumpEventQueue();

      expect(values, hasLength(1));
      expect(values.single?.periodStartDay, defaultPeriodStartDay);
      expect(values.single?.mainCurrency, defaultMainCurrency);
      expect(values.single?.subcategoriesEnabled, isTrue);
    });

    test('the display settings turn subcategories off and on', () async {
      sources.answerAll();
      await pumpEventQueue();
      expect(values.single?.subcategoriesEnabled, isTrue);

      sources.display.add({'subcategories_enabled': false});
      await pumpEventQueue();
      expect(values.map((h) => h?.subcategoriesEnabled), [true, false]);

      // Not a bool: the default.
      sources.display.add({'subcategories_enabled': 'no'});
      await pumpEventQueue();
      expect(values.map((h) => h?.subcategoriesEnabled), [true, false, true]);
    });

    test(
      'gives every change, but never the same value twice in a row',
      () async {
        sources.answerAll();
        await pumpEventQueue();
        // The same data again, and a field the household does not show.
        sources.household.add({..._householdDoc, 'schema_version': 1});
        sources.member.add(_member());
        await pumpEventQueue();
        expect(values, hasLength(1));

        sources.household.add({..._householdDoc, 'name': 'Nhà mới'});
        await pumpEventQueue();
        expect(values.map((h) => h?.name), ['Nhà Minh', 'Nhà mới']);
      },
    );

    test('an ended membership or a missing household gives null', () async {
      sources.answerAll();
      await pumpEventQueue();
      sources.member.add(_member(status: 'left'));
      await pumpEventQueue();
      expect(values.last, isNull);

      sources.household.add(null);
      await pumpEventQueue();
      expect(values, hasLength(2), reason: 'null twice is given once');

      sources.household.add(_householdDoc);
      sources.member.add(_member());
      await pumpEventQueue();
      expect(values.last?.name, 'Nhà Minh');
    });

    test('the first error stops all five and is the only error', () async {
      sources.answerAll();
      await pumpEventQueue();
      expect(sources.listened, everyElement(isTrue));

      sources.period.addError(StateError('permission-denied'));
      await pumpEventQueue();

      expect(errors, [isA<StateError>()]);
      expect(sources.cancelled, everyElement(isTrue));
      // Nothing more comes once stopped.
      sources.household.add({..._householdDoc, 'name': 'Nhà mới'});
      sources.member.addError(StateError('later'));
      await pumpEventQueue();
      expect(values, hasLength(1));
      expect(errors, hasLength(1));
    });

    test('an error before all five answered stops all five too', () async {
      sources.household.addError(StateError('x'));
      await pumpEventQueue();

      expect(values, isEmpty);
      expect(errors, hasLength(1));
      expect(sources.cancelled, everyElement(isTrue));
    });

    test('cancelling the result cancels all five', () async {
      sources.answerAll();
      await pumpEventQueue();

      await subscription.cancel();

      expect(sources.cancelled, everyElement(isTrue));
    });
  });

  group('FirestoreHouseholdRepository without Firebase', () {
    test('the streams fail as stream errors instead of throwing', () async {
      final repository = FirestoreHouseholdRepository(isWeb: false);

      await expectLater(
        repository.watchMemberships('u1'),
        emitsError(isA<Object>()),
      );
      await expectLater(
        repository.watchHousehold('h1', 'u1'),
        emitsError(isA<Object>()),
      );
    });

    test('a read error is reported with its code only', () async {
      final reporter = RecordingErrorReporter();
      final repository = FirestoreHouseholdRepository(
        reporter: reporter,
        isWeb: false,
      );

      await expectLater(
        repository.watchMemberships('u1'),
        emitsError(isA<Object>()),
      );
      await expectLater(
        repository.watchHousehold('h1', 'u1'),
        emitsError(isA<Object>()),
      );
      await pumpEventQueue();

      expect(reporter.recorded.map((r) => r.reason), [
        readMembershipsFailedReason,
        readHouseholdFailedReason,
      ]);
      for (final report in reporter.recorded) {
        expect(report.error, isA<HouseholdReadFailedError>());
        // Firebase is not started: its `no-app` code.
        expect((report.error as HouseholdReadFailedError).code, 'no-app');
        expect(report.error.toString(), isNot(contains('u1')));
        expect(report.error.toString(), isNot(contains('h1')));
      }
    });
  });

  group('watchHousehold on a fake Firestore', () {
    /// Listens to household h1 of user u1, then fails the household
    /// document with [error]; returns the errors heard and the reporter.
    Future<(List<Object>, RecordingErrorReporter)> failWith(
      Object error,
    ) async {
      final reporter = RecordingErrorReporter();
      final firestore = _DocFirestore();
      final repository = FirestoreHouseholdRepository(
        reporter: reporter,
        firestore: firestore,
        isWeb: false,
      );
      final errors = <Object>[];
      final subscription = repository
          .watchHousehold('h1', 'u1')
          .listen((_) {}, onError: errors.add);
      await pumpEventQueue();
      firestore.docs['households/h1']!.addError(error);
      await pumpEventQueue();
      await subscription.cancel();
      return (errors, reporter);
    }

    test('permission-denied (the membership ended) goes on to the listener '
        'and is not reported', () async {
      final (errors, reporter) = await failWith(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );

      expect(errors, hasLength(1));
      expect(reporter.recorded, isEmpty);
    });

    test('any other error goes on and is reported with its code', () async {
      final (errors, reporter) = await failWith(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );

      expect(errors, hasLength(1));
      expect(reporter.recorded.single.reason, readHouseholdFailedReason);
      expect(
        (reporter.recorded.single.error as HouseholdReadFailedError).code,
        'unavailable',
      );
    });
  });

  test('HouseholdReadFailedError keeps the code of a Firebase error only', () {
    final error = HouseholdReadFailedError.of(
      FirebaseException(
        plugin: 'cloud_firestore',
        code: 'failed-precondition',
        message: 'The query requires an index: households/h1/members ...',
      ),
    );

    expect(error.code, 'failed-precondition');
    expect(error.toString(), 'HouseholdReadFailedError(failed-precondition)');
    expect(HouseholdReadFailedError.of(StateError('x')).code, 'unexpected');
  });
}

const Map<String, Object?> _householdDoc = {
  'id': 'h1',
  'name': 'Nhà Minh',
  'owner_uid': 'u1',
  'deleted_at': null,
};

/// The five document streams of [combineHouseholdDocuments], recording
/// whether each was listened to and cancelled.
class _Sources {
  new() {
    for (var i = 0; i < 5; i++) {
      _controllers.add(
        StreamController<Map<String, Object?>?>(
          onListen: () => listened[i] = true,
          onCancel: () => cancelled[i] = true,
        ),
      );
    }
  }

  final List<StreamController<Map<String, Object?>?>> _controllers = [];

  /// Whether each stream (household, member, period, currency, display)
  /// was listened to.
  final List<bool> listened = List.filled(5, false);

  /// Whether each stream was cancelled.
  final List<bool> cancelled = List.filled(5, false);

  StreamController<Map<String, Object?>?> get household => _controllers[0];
  StreamController<Map<String, Object?>?> get member => _controllers[1];
  StreamController<Map<String, Object?>?> get period => _controllers[2];
  StreamController<Map<String, Object?>?> get currency => _controllers[3];
  StreamController<Map<String, Object?>?> get display => _controllers[4];

  Stream<CurrentHousehold?> combined() => combineHouseholdDocuments(
    householdId: 'h1',
    household: household.stream,
    member: member.stream,
    period: period.stream,
    currency: currency.stream,
    display: display.stream,
  );

  /// Answers all five: the owner's active household, periods from day 1,
  /// VND, no display settings.
  void answerAll() {
    household.add(_householdDoc);
    member.add(_member());
    period.add({'start_day': 1});
    currency.add({'main_currency': 'VND'});
    display.add(null);
  }
}

/// A [FirebaseFirestore] whose documents each give the snapshot stream of
/// [docs] at their path.
class _DocFirestore extends Fake implements FirebaseFirestore {
  final Map<String, StreamController<DocumentSnapshot<Map<String, dynamic>>>>
  docs = {};

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _DocCollection(this, path);
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
class _DocCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  new(this.store, this.path);

  final _DocFirestore store;

  @override
  final String path;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? id]) =>
      _WatchedDoc(store, '$path/$id');
}

// Sealed too, see above.
// ignore: subtype_of_sealed_class
class _WatchedDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  new(this.store, this.path);

  final _DocFirestore store;

  @override
  final String path;

  @override
  CollectionReference<Map<String, dynamic>> collection(String name) =>
      _DocCollection(store, '$path/$name');

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => store.docs
      .putIfAbsent(
        path,
        StreamController<DocumentSnapshot<Map<String, dynamic>>>.new,
      )
      .stream;
}
