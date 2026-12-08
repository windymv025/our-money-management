import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The ⋮ menu button of S26 and S27 on the top bar.
final Finder accountDetailMenu = find.byKey(
  const ValueKey('account-detail-menu'),
);

/// The "Điều chỉnh số dư" item of that menu (once it is open).
final Finder accountDetailAdjust = find.byKey(
  const ValueKey('account-detail-adjust'),
);

/// Opens the ⋮ menu of S26 or S27.
Future<void> openAccountDetailMenu(WidgetTester tester) async {
  await tester.tap(accountDetailMenu);
  await tester.pumpAndSettle();
}

/// Opens the ⋮ menu and taps "Điều chỉnh số dư".
Future<void> tapAdjustBalance(WidgetTester tester) async {
  await openAccountDetailMenu(tester);
  await tester.tap(accountDetailAdjust);
  await tester.pumpAndSettle();
}
