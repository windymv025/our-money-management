import 'package:our_money/services/home_screen_hint_service.dart';

/// A [HomeScreenHintService] for tests: a Safari tab on an iPhone when
/// [inIphoneSafariTab], Safari on an iPhone at all (a tab or the Home
/// Screen) when [onIphoneSafari] (by default as [inIphoneSafariTab]), S5
/// not shown yet unless [wasShown]; counts [markShown] calls and remembers
/// them like the real service.
class FakeHomeScreenHintService implements HomeScreenHintService {
  /// Creates the fake, by default a Safari tab on an iPhone where S5 has not
  /// shown yet.
  new({
    this.inIphoneSafariTab = true,
    bool? onIphoneSafari,
    this.wasShown = false,
    this.onMarkShown,
  }) : onIphoneSafari = onIphoneSafari ?? inIphoneSafariTab;

  @override
  final bool inIphoneSafariTab;

  @override
  final bool onIphoneSafari;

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
