import 'dart:async';

import 'package:our_money/app/providers.dart';
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/app/router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'quick_record_entry.g.dart';

/// Receives the quick-record locations that surfaces outside the app send
/// (Story 12.2): the taps on the reminder notification and its "Ghi ngay"
/// button, while the app runs and when they started it. Each goes through
/// [allowedQuickRecordLocation] (AD-28) and then to the router, whose
/// `redirect` applies the sign-in, consent, household and role gates.
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
void quickRecordEntry(Ref ref) {
  final scheduler = ref.watch(reminderSchedulerProvider);
  final router = ref.watch(routerProvider);
  void open(String? location) {
    if (location == null || !ref.mounted) return;
    router.go(allowedQuickRecordLocation(location));
  }

  final taps = scheduler.taps.listen(open);
  ref.onDispose(() => unawaited(taps.cancel()));
  unawaited(scheduler.takeLaunchLocation().then(open));
}
