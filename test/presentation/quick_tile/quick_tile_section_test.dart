import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/services/quick_record_surface.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_quick_notification.dart';
import '../../support/fake_quick_record_surface.dart';
import '../../support/fake_reminder_scheduler.dart';

const String _settingsPath = '/household/settings';

void main() {
  late FakeQuickRecordSurface surface;

  setUp(() => surface = FakeQuickRecordSurface());

  Future<void> pump(
    WidgetTester tester, {
    HouseholdRole role = HouseholdRole.owner,
    bool writeLocked = false,
  }) => pumpAuthApp(
    tester,
    auth: FakeAuthService.signedIn(),
    households: FakeHouseholdRepository.owner(
      testHousehold(role: role, writeLocked: writeLocked),
    ),
    quickRecord: surface,
    quickNotification: FakeQuickNotification(),
    reminders: FakeReminderScheduler(),
    location: _settingsPath,
  );

  final row = find.byKey(const ValueKey('settings-quick-tile'));
  final manual = find.byKey(const ValueKey('settings-quick-tile-manual'));

  group('"Thêm ô vào Cài đặt nhanh"', () {
    testWidgets('shows to the owner and a Recorder', (tester) async {
      for (final role in [HouseholdRole.owner, HouseholdRole.editor]) {
        await pump(tester, role: role);
        expect(row, findsOneWidget, reason: '$role');
        expect(find.text('Thêm ô vào Cài đặt nhanh'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('does not show to a viewer or a locked Recorder', (
      tester,
    ) async {
      await pump(tester, role: HouseholdRole.viewer);
      expect(row, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(tester, writeLocked: true, role: HouseholdRole.editor);
      expect(row, findsNothing);
    });

    testWidgets('does not show where there is no such surface', (tester) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        households: FakeHouseholdRepository.owner(),
        location: _settingsPath,
      );
      expect(row, findsNothing);
    });

    testWidgets('asks the system, and a tile added shows nothing more', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(surface.addTileRequests, 1);
      expect(manual, findsNothing);
    });

    for (final outcome in [
      QuickTileAddOutcome.alreadyAdded,
      QuickTileAddOutcome.declined,
      QuickTileAddOutcome.failed,
    ]) {
      testWidgets('$outcome shows no instructions', (tester) async {
        surface.addTileOutcome = outcome;
        await pump(tester);
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(manual, findsNothing);
      });
    }

    testWidgets('an Android without the dialog explains how to add it', (
      tester,
    ) async {
      surface.addTileOutcome = QuickTileAddOutcome.needsManual;
      await pump(tester);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(manual, findsOneWidget);
      expect(find.text('Thêm ô Ghi Chi'), findsOneWidget);

      await tester.tap(find.text('Đã hiểu'));
      await tester.pumpAndSettle();
      expect(manual, findsNothing);
    });
  });
}
