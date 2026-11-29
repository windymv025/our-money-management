import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_repository.dart';

/// ID of the household of [FakeHouseholdRepository.owner] by default.
const String testHouseholdId = '019a0000-0000-7000-8000-000000000001';

/// Name of the household of [FakeHouseholdRepository.owner] by default.
const String testHouseholdName = 'Nhà Minh';

/// A household named [name] where the user has [role] (locked when
/// [writeLocked]), with periods from day [periodStartDay] and
/// [mainCurrency].
CurrentHousehold testHousehold({
  String id = testHouseholdId,
  String name = testHouseholdName,
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
  int periodStartDay = defaultPeriodStartDay,
  String mainCurrency = defaultMainCurrency,
}) => CurrentHousehold(
  id: id,
  name: name,
  role: role,
  writeLocked: writeLocked,
  periodStartDay: periodStartDay,
  mainCurrency: mainCurrency,
);

/// The membership of [uid] in [household], active unless [status] says
/// otherwise.
HouseholdMembership membershipOf(
  CurrentHousehold household,
  String uid, {
  MemberStatus status = MemberStatus.active,
}) => HouseholdMembership(
  householdId: household.id,
  uid: uid,
  role: household.role,
  status: status,
  membershipId: 'm-${household.id}',
);

/// A [HouseholdRepository] for tests: the households are set by hand
/// ([emit], [emitError]) and shared by every user, the current household
/// possibly answered apart ([householdAnswer]); [create] answers with
/// [resultFor] (success by default), optionally waits for [hold], keeps
/// every call in [calls], and on success adds the new household as the
/// server would.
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

  /// The status of the user's membership per household ID, active when not
  /// set, so a test can end a membership (`left`, `removed`).
  final Map<String, MemberStatus> statuses = {};

  /// When set, [watchHousehold] answers with the stream it returns instead
  /// of the household of the memberships, so a test can keep the current
  /// household loading, missing or failing while its membership is active.
  Stream<CurrentHousehold?> Function()? householdAnswer;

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
            ),
        ],
      );

  @override
  Stream<CurrentHousehold?> watchHousehold(String householdId, String uid) =>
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

  /// Closes the streams.
  Future<void> dispose() => _changes.close();
}

/// "Now" in widget tests: 24 Nov 2026, 10:16 local time, so Home's period
/// and the goldens never depend on the day the tests run.
final DateTime testNow = DateTime(2026, 11, 24, 10, 16);

/// The clock of widget tests, always at [testNow].
DateTime testClock() => testNow;
