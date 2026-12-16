import 'dart:async';

import 'package:our_money/domain/plan/plan_ports.dart';
import 'package:our_money/domain/settings/theme_entitlement.dart';

/// The [ThemeEntitlement] once plans exist (Story 18.1, FR-25): the paid
/// colour themes are unlocked while the open household has a paid plan, from
/// any source. It reads the plan through [PlanReader], which runs
/// `effectivePlan` on the device, so an expiry locks them again at once; the
/// cached plan answers offline. Chosen over `FreeThemeEntitlement` by Remote
/// Config `plan_source_enabled`.
class PlanThemeEntitlement implements ThemeEntitlement {
  /// Creates the adapter. `householdIds` gives the ID of the open household
  /// (or `null` when none), then every change.
  const new(this._reader, this._householdIds);

  final PlanReader _reader;
  final Stream<String?> Function() _householdIds;

  @override
  Stream<bool> watchPaidThemes() async* {
    StreamSubscription<bool>? inner;
    final controller = StreamController<bool>();
    final outer = _householdIds().listen((id) {
      unawaited(inner?.cancel());
      inner = id == null
          ? (Stream.value(false).listen(controller.add))
          : _reader
                .watchPlan(id)
                .map((plan) => plan.isPaid)
                .listen(controller.add, onError: (Object _) {});
    }, onDone: () => unawaited(controller.close()));
    controller.onCancel = () async {
      await inner?.cancel();
      await outer.cancel();
    };
    yield* controller.stream.distinct();
  }
}
