import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/shell/destination_page.dart';

import '../../support/shell_harness.dart';

/// The routes before Story 4.19 (money accounts and funds under the
/// household) still lead to the right screen: saved links, browser history
/// and old notifications keep working.
void main() {
  AppDestination shown(WidgetTester tester) =>
      tester.widget<DestinationPage>(find.byType(DestinationPage)).destination;

  for (final (old, now, destination) in [
    ('/household/accounts', '/accounts', AppDestination.accounts),
    ('/household/funds', '/accounts/funds', AppDestination.funds),
  ]) {
    testWidgets('$old goes to $now', (tester) async {
      final router = await pumpShell(tester, location: old);

      expect(currentPath(router), now);
      expect(shown(tester), destination);
      expect(find.byType(AppShell), findsOneWidget);
    });
  }

  testWidgets('/household/accounts/<id> goes to /accounts/<id>', (
    tester,
  ) async {
    final router = await pumpShell(tester, location: '/household/accounts/a-1');

    expect(currentPath(router), '/accounts/a-1');
    expect(shown(tester), AppDestination.accounts);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('/household/accounts/<id> keeps an encoded ID', (tester) async {
    final router = await pumpShell(
      tester,
      location: '/household/accounts/a%20b',
    );

    expect(currentPath(router), AppRoutes.accountDetail('a b'));
    expect(currentPath(router), '/accounts/a%20b');
  });

  testWidgets(
    '/household/accounts/<id>/transaction/<t> goes below the account',
    (tester) async {
      final router = await pumpShell(
        tester,
        location: '/household/accounts/a-1/transaction/t-1',
      );

      // No such transaction in the ledger: S12 sends the user back to S26.
      expect(currentPath(router), '/accounts/a-1');
      expect(shown(tester), AppDestination.accounts);
    },
  );

  testWidgets('the paths of the old Home lead to the book and the accounts '
      '(Story 24.15)', (tester) async {
    for (final (from, to, destination) in [
      ('/home', '/book', AppDestination.book),
      ('/home?x=1', '/book', AppDestination.book),
      ('/home/account/a-1', '/accounts/a-1', AppDestination.accounts),
      ('/home/transaction/t-1', '/book/transaction/t-1', AppDestination.book),
      (
        '/home/account/a-1/transaction/t-1',
        '/accounts/a-1/transaction/t-1',
        AppDestination.accounts,
      ),
    ]) {
      final router = await pumpShell(tester, location: from);

      expect(currentPath(router), to, reason: from);
      expect(shown(tester), destination, reason: from);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('the hub stays at /household, a tab since Story 24.15', (
    tester,
  ) async {
    final router = await pumpShell(tester, location: '/household');

    expect(currentPath(router), '/household');
    expect(shown(tester), AppDestination.householdHub);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('the screens of the hub keep their paths, outside the shell', (
    tester,
  ) async {
    for (final destination in [
      AppDestination.householdMembers,
      AppDestination.householdSettings,
      AppDestination.categories,
      AppDestination.templates,
      AppDestination.recurring,
      AppDestination.trash,
      AppDestination.settings,
    ]) {
      final router = await pumpShell(tester, location: destination.path);

      expect(currentPath(router), destination.path);
      expect(shown(tester), destination);
      expect(find.byType(AppShell), findsNothing, reason: destination.path);
    }
  });
}
