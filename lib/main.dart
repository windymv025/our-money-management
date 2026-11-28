import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:our_money/app/bootstrap.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/services/backend_target.dart';

void main() {
  // Resolved before anything else so a missing or wrong flavor, or the
  // Emulator flag on prod, stops the app with a StateError instead of
  // starting against the wrong environment.
  final flavor = currentFlavor();
  final target = currentBackendTarget(flavor);
  // Path URLs on the web (`/reports`, not `/#/reports`) so links open their
  // route; the Worker serves index.html for every path. No-op elsewhere.
  usePathUrlStrategy();
  bootstrap(flavor, target: target);
}
