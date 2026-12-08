import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final Finder _more = find.byKey(const ValueKey('reports-more'));
final Finder _adjustments = find.byKey(const ValueKey('reports-adjustments'));

/// Opens the ⋮ menu of the reports' top bar.
Future<void> openReportsMenu(WidgetTester tester) async {
  await tester.tap(_more);
  await tester.pumpAndSettle();
}

/// Toggles "Loại Giao dịch điều chỉnh khỏi Thu/Chi" from the ⋮ menu.
Future<void> toggleReportsAdjustments(WidgetTester tester) async {
  await openReportsMenu(tester);
  await tester.tap(_adjustments);
  await tester.pumpAndSettle();
}

/// Whether the menu item "Loại Giao dịch điều chỉnh khỏi Thu/Chi" is
/// checked; opens the menu and closes it again.
Future<bool> reportsAdjustmentsChecked(WidgetTester tester) async {
  await openReportsMenu(tester);
  final checked = tester
      .widget<CheckedPopupMenuItem<Object?>>(_adjustments)
      .checked;
  await tester.tapAt(const Offset(2, 2));
  await tester.pumpAndSettle();
  return checked;
}
