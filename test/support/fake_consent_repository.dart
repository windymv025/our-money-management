import 'dart:async';

import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/consent/consent_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

/// A consent state with core consent for the current terms ([policy]) and
/// the optional [choices].
ConsentState acceptedConsent({
  PolicyInfo policy = const PolicyInfo(),
  ConsentChoices choices = const ConsentChoices(),
}) => ConsentState(
  policy: policy,
  coreAccepted: true,
  analyticsEnabled: choices.analytics,
  errorReportsEnabled: choices.errorReports,
  previousChoices: choices,
);

/// A consent state without core consent for [policy]; [previousChoices]
/// are the choices of an earlier consent, if any.
ConsentState noConsent({
  PolicyInfo policy = const PolicyInfo(),
  ConsentChoices previousChoices = const ConsentChoices(),
}) => ConsentState(policy: policy, previousChoices: previousChoices);

/// One call to [FakeConsentRepository.record].
typedef FakeConsentCall = ({
  ConsentChoices choices,
  int policyVersion,
  String locale,
});

/// A [ConsentRepository] for tests: the state is set by hand ([emit],
/// [emitError]) and shared by every user, [record] answers with
/// [resultFor] (success by default), optionally waits for [hold], keeps
/// every call in [calls], and on success emits the accepted state as the
/// server would.
class FakeConsentRepository implements ConsentRepository {
  /// A repository whose state has not answered yet (loading), until [emit].
  new loading();

  /// A repository whose user consented to the current terms.
  new accepted([ConsentState? state]) {
    emit(state ?? acceptedConsent());
  }

  /// A repository whose user has not consented (yet, or to these terms).
  new none([ConsentState? state]) {
    emit(state ?? noConsent());
  }

  final StreamController<ConsentState> _states =
      StreamController<ConsentState>.broadcast();
  ConsentState? _state;
  Object? _error;

  /// The state emitted last.
  ConsentState? get state => _state;

  /// Called when the listener of a [watch] stream cancels it.
  void Function()? onWatchCancel;

  /// The uids [watch] was called for, in order.
  final List<String> watchedUids = [];

  /// Every [record] call, in order.
  final List<FakeConsentCall> calls = [];

  /// The answer of a [record] call.
  Result<void, Failure> Function(FakeConsentCall call) resultFor = (_) =>
      const Ok(null);

  /// When set, every [record] call waits for it before answering.
  Completer<void>? hold;

  /// Whether a successful [record] emits the accepted state.
  bool acceptOnRecord = true;

  /// Sets the state and tells the listeners.
  void emit(ConsentState state) {
    _state = state;
    _error = null;
    _states.add(state);
  }

  /// Fails the state stream with [error].
  void emitError(Object error) {
    _error = error;
    _states.addError(error);
  }

  @override
  Stream<ConsentState> watch(String uid) {
    watchedUids.add(uid);
    StreamSubscription<ConsentState>? source;
    late final StreamController<ConsentState> controller;
    controller = StreamController<ConsentState>(
      onListen: () => source = _watch().listen(
        controller.add,
        onError: controller.addError,
        onDone: controller.close,
      ),
      onPause: () => source?.pause(),
      onResume: () => source?.resume(),
      onCancel: () {
        onWatchCancel?.call();
        return source?.cancel();
      },
    );
    return controller.stream;
  }

  Stream<ConsentState> _watch() async* {
    final error = _error;
    if (error != null) {
      yield* Stream<ConsentState>.error(error);
      return;
    }
    final state = _state;
    if (state != null) yield state;
    yield* _states.stream;
  }

  @override
  Future<Result<void, Failure>> record({
    required ConsentChoices choices,
    required int policyVersion,
    required String locale,
  }) async {
    final call = (
      choices: choices,
      policyVersion: policyVersion,
      locale: locale,
    );
    calls.add(call);
    await hold?.future;
    final result = resultFor(call);
    if (result.isOk && acceptOnRecord) {
      emit(
        acceptedConsent(
          policy: _state?.policy ?? PolicyInfo(version: policyVersion),
          choices: choices,
        ),
      );
    }
    return result;
  }

  /// Closes the state stream.
  Future<void> dispose() => _states.close();
}
