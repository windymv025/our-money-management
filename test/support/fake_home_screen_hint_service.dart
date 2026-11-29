import 'package:our_money/services/home_screen_hint_service.dart';

/// A [HomeScreenHintService] for tests: Safari on an iPhone when
/// [inIphoneSafariTab], S5 not shown yet unless [wasShown]; counts
/// [markShown] calls and remembers them like the real service.
class FakeHomeScreenHintService implements HomeScreenHintService {
  /// Creates the fake, by default a Safari tab on an iPhone where S5 has not
  /// shown yet.
  new({this.inIphoneSafariTab = true, this.wasShown = false, this.onMarkShown});

  @override
  final bool inIphoneSafariTab;

  @override
  bool wasShown;

  /// Called by [markShown], for example to see what is on screen then.
  final void Function()? onMarkShown;

  /// How many times [markShown] was called.
  int marks = 0;

  @override
  void markShown() {
    marks++;
    wasShown = true;
    onMarkShown?.call();
  }
}
