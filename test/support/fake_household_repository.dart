import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_repository.dart';
import 'package:our_money/domain/household/join_household.dart';
import 'package:our_money/domain/period/period.dart';

/// ID of the household of [FakeHouseholdRepository.owner] by default.
const String testHouseholdId = '019a0000-0000-7000-8000-000000000001';

/// Name of the household of [FakeHouseholdRepository.owner] by default.
const String testHouseholdName = 'Nhà Minh';

/// ID of the household the invites of [FakeHouseholdRepository] lead to by
/// default: newer than [testHouseholdId].
const String testInviteHouseholdId = '019a0000-0000-7000-8000-000000000009';

/// Name of the household of [testInviteHouseholdId].
const String testInviteHouseholdName = 'Nhà Lan';

/// A valid invite code (28 characters of the code alphabet).
const String testInviteCode = 'ABCDEFGH23456789JKMNPQRSTVWX';

/// The answer about an invite to [testInviteHouseholdId] for an editor,
/// with [status].
JoinAnswer testJoinAnswer(
  JoinStatus status, {
  String householdId = testInviteHouseholdId,
  String householdName = testInviteHouseholdName,
  HouseholdRole role = HouseholdRole.editor,
}) => JoinAnswer(
  status: status,
  householdId: householdId,
  householdName: householdName,
  role: role,
);

/// One call of [FakeHouseholdRepository.checkInvite] (`join` false) or
/// [FakeHouseholdRepository.redeemInvite] (`join` true).
typedef InviteCall = ({String code, bool join});

/// A household named [name] where the user has [role] (locked when
/// [writeLocked]), with periods from day [periodStartDay], weeks from
/// [weekStartDay], [mainCurrency] and subcategories on unless
/// [subcategoriesEnabled] is false and carry-over off unless
/// [carryOverEnabled].
CurrentHousehold testHousehold({
  String id = testHouseholdId,
  String name = testHouseholdName,
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
  int periodStartDay = defaultPeriodStartDay,
  int weekStartDay = defaultWeekStartDay,
  String mainCurrency = defaultMainCurrency,
  bool subcategoriesEnabled = true,
  bool carryOverEnabled = false,
  DateTime? createdAt,
}) => CurrentHousehold(
  id: id,
  name: name,
  role: role,
  writeLocked: writeLocked,
  periodStartDay: periodStartDay,
  weekStartDay: weekStartDay,
  mainCurrency: mainCurrency,
  subcategoriesEnabled: subcategoriesEnabled,
  carryOverEnabled: carryOverEnabled,
  createdAt: createdAt,
);

/// The membership of [uid] in [household], active unless [status] says
/// otherwise, in a household deleted when [householdDeleted].
HouseholdMembership membershipOf(
  CurrentHousehold household,
  String uid, {
  MemberStatus status = MemberStatus.active,
  bool householdDeleted = false,
}) => HouseholdMembership(
  householdId: household.id,
  uid: uid,
  role: household.role,
  status: status,
  membershipId: 'm-${household.id}',
  householdDeleted: householdDeleted,
);

/// A [HouseholdRepository] for tests: the households are set by hand
/// ([emit], [emitError]) and shared by every user, the current household
/// possibly answered apart ([householdAnswer]); [create] answers with
/// [resultFor] (success by default), optionally waits for [hold], keeps
/// every call in [calls], and on success adds the new household as the
/// server would. [checkInvite] and [redeemInvite] answer with
/// [inviteResultFor] (an editor invite to [testInviteHouseholdId] by
/// default), optionally wait for [inviteHold], keep every call in
/// [inviteCalls], and after [JoinStatus.joined] add the household with the
/// invite's role, as the server would.
class FakeHouseholdRepository implements HouseholdRepository {
  /// A repository whose households have not answered yet (loading), until
  /// [emit].
  new loading();

  /// A repository whose user belongs to no household.
  new none() {
    emit(const []);
  }

  /// A repository whose user is a member of [household] (by default
  /// [testHousehold], as its owner).
  new owner([CurrentHousehold? household]) {
    emit([household ?? testHousehold()]);
  }

  final StreamController<List<CurrentHousehold>> _changes =
      StreamController<List<CurrentHousehold>>.broadcast();
  List<CurrentHousehold>? _households;
  Object? _error;

  /// The households emitted last, or `null` while loading.
  List<CurrentHousehold>? get households => _households;

  /// Every [create] call, in order.
  final List<CreateHouseholdRequest> calls = [];

  /// The answer of a [create] call.
  Result<void, Failure> Function(CreateHouseholdRequest request) resultFor = (
    _,
  ) => const Ok(null);

  /// When set, every [create] call waits for it before answering.
  Completer<void>? hold;

  /// Every [checkInvite] and [redeemInvite] call, in order.
  final List<InviteCall> inviteCalls = [];

  /// The answer of a [checkInvite] (`join` false) or [redeemInvite]
  /// (`join` true) call.
  Result<JoinAnswer, Failure> Function(String code, {required bool join})
  inviteResultFor = (_, {required join}) =>
      Ok(testJoinAnswer(join ? JoinStatus.joined : JoinStatus.invited));

  /// When set, every [checkInvite] and [redeemInvite] call waits for it
  /// before answering.
  Completer<void>? inviteHold;

  /// Whether a [JoinStatus.joined] answer adds the household at once; a
  /// test turns it off to hold the new membership back.
  bool emitOnJoin = true;

  /// The status of the user's membership per household ID, active when not
  /// set, so a test can end a membership (`left`, `removed`); see also
  /// [deleted].
  final Map<String, MemberStatus> statuses = {};

  /// The IDs of the households whose membership carries the tombstone of
  /// `deleteHousehold` (`household_deleted_at`, Story 5.3).
  final Set<String> deleted = {};

  /// When set, [watchHousehold] answers with the stream it returns instead
  /// of the household of the memberships, so a test can keep the current
  /// household loading, missing or failing while its membership is active.
  Stream<CurrentHousehold?> Function()? householdAnswer;

  /// Like [householdAnswer], for one household ID only; checked first.
  final Map<String, Stream<CurrentHousehold?> Function()> householdAnswers = {};

  /// Sets the households of the user and tells the listeners.
  void emit(List<CurrentHousehold> households) {
    _households = List.unmodifiable(households);
    _error = null;
    _changes.add(_households!);
  }

  /// Fails the streams with [error].
  void emitError(Object error) {
    _error = error;
    _changes.addError(error);
  }

  Stream<List<CurrentHousehold>> _watch() async* {
    final error = _error;
    if (error != null) {
      yield* Stream<List<CurrentHousehold>>.error(error);
      return;
    }
    final households = _households;
    if (households != null) yield households;
    yield* _changes.stream;
  }

  @override
  Stream<List<HouseholdMembership>> watchMemberships(String uid) =>
      _watch().map(
        (households) => [
          for (final household in households)
            membershipOf(
              household,
              uid,
              status: statuses[household.id] ?? MemberStatus.active,
              householdDeleted: deleted.contains(household.id),
            ),
        ],
      );

  @override
  Stream<CurrentHousehold?> watchHousehold(String householdId, String uid) =>
      householdAnswers[householdId]?.call() ??
      householdAnswer?.call() ??
      _watch().map((households) {
        for (final household in households) {
          if (household.id == householdId) return household;
        }
        return null;
      });

  @override
  Future<Result<void, Failure>> create(CreateHouseholdRequest request) async {
    calls.add(request);
    await hold?.future;
    final result = resultFor(request);
    if (result.isOk) {
      emit([
        ...?_households,
        CurrentHousehold(
          id: request.householdId,
          name: request.name,
          role: HouseholdRole.owner,
          periodStartDay: request.periodStartDay,
          mainCurrency: request.mainCurrency,
        ),
      ]);
    }
    return result;
  }

  @override
  Future<Result<JoinAnswer, Failure>> checkInvite(String code) =>
      _invite(code, join: false);

  @override
  Future<Result<JoinAnswer, Failure>> redeemInvite(String code) =>
      _invite(code, join: true);

  Future<Result<JoinAnswer, Failure>> _invite(
    String code, {
    required bool join,
  }) async {
    inviteCalls.add((code: code, join: join));
    await inviteHold?.future;
    final result = inviteResultFor(code, join: join);
    if (result case Ok(value: final answer)
        when emitOnJoin && answer.status == JoinStatus.joined) {
      statuses.remove(answer.householdId);
      emit([
        for (final household in _households ?? const <CurrentHousehold>[])
          if (household.id != answer.householdId) household,
        CurrentHousehold(
          id: answer.householdId,
          name: answer.householdName,
          role: answer.role,
        ),
      ]);
    }
    return result;
  }

  /// Closes the streams.
  Future<void> dispose() => _changes.close();
}

/// "Now" in widget tests: 24 Nov 2026, 10:16 local time, so Home's period
/// and the goldens never depend on the day the tests run.
final DateTime testNow = DateTime(2026, 11, 24, 10, 16);

/// The clock of widget tests, always at [testNow].
DateTime testClock() => testNow;
