import 'package:our_money/app/bootstrap.dart';
import 'package:our_money/app/flavor.dart';

void main() {
  // Resolved before anything else so a missing or wrong flavor stops the app
  // with a StateError instead of starting against the wrong environment.
  final flavor = currentFlavor();
  bootstrap(flavor);
}
