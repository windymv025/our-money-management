import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_detail_screen.dart';
import 'package:our_money/presentation/accounts/account_form_screen.dart';
import 'package:our_money/presentation/accounts/balance_adjustment_screen.dart';
import 'package:our_money/presentation/accounts/deleted_accounts_screen.dart';
import 'package:our_money/presentation/auth/create_account_screen.dart';
import 'package:our_money/presentation/auth/email_sign_in_screen.dart';
import 'package:our_money/presentation/auth/reset_password_screen.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/auth/sign_out_dialog.dart';
import 'package:our_money/presentation/book/book_filter_bar.dart';
import 'package:our_money/presentation/book/book_period_rows.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_toolbar.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/transaction_detail.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/categories/category_form_screen.dart';
import 'package:our_money/presentation/categories/delete_category_screen.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/home/home_balances.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/home_screen_hint/home_screen_hint_sheet.dart';
import 'package:our_money/presentation/household/create_household_screen.dart';
import 'package:our_money/presentation/household/household_settings_screen.dart';
import 'package:our_money/presentation/household/members_screen.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/recurring/recurring_form_screen.dart';
import 'package:our_money/presentation/reports/reports_screen.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';
import 'package:our_money/presentation/templates/template_form_screen.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/update/update_required_screen.dart';

import '../support/auth_harness.dart';
import '../support/book_harness.dart';
import '../support/fake_auth_service.dart';
import '../support/fake_consent_repository.dart';
import '../support/fake_feature_flags.dart';
import '../support/fake_home_screen_hint_service.dart';
import '../support/fake_household_repository.dart';
import '../support/ledger_fixtures.dart';
import '../support/ledger_seed.dart';
import '../support/long_text_localizations.dart';
import '../support/record_harness.dart' show typeOnKeypad;
import '../support/reports_menu.dart';
import '../support/shell_harness.dart' show pumpShell;
import '../support/sync_issues_fixtures.dart';

/// The layouts every screen must hold, each with every string 40% longer.
const List<({String name, Size size, double textScale})> _layouts = [
  // The narrowest phone and the largest text size of NFR-11.
  (name: '360×800, 200% text', size: Size(360, 800), textScale: 2),
  // Web reflow down to 320 CSS px (Story 1.9, WCAG 1.4.10).
  (name: '320×640, 100% text', size: Size(320, 640), textScale: 1),
];

/// Every screen of Epic 1, S36, S5, S7, S3, S20, S21 and S11 included, at
/// 360×800 with 200% text and at 320×640 with 100% text, with every string
/// 40% longer, in both languages (NFR-11, DESIGN "Co giãn chữ"): nothing
/// overflows, so nothing needs a sideways scroll. An overflow is a Flutter
/// error, which fails the test.
void main() {
  test('long strings are 40% longer and keep their placeholders', () {
    expect(lengthened('Sổ'), 'Sổ ');
    expect(lengthened('abcdefghij'), 'abcdefghij abc');
    final long = LongTextLocalizations(const Locale('vi'));
    final base = lookupAppLocalizations(const Locale('vi'));
    expect(
      long.navHome.length,
      greaterThanOrEqualTo(base.navHome.length * 1.4),
    );
    expect(long.settingsTextSizeValue(150), startsWith('150%'));
    expect(long.pendingSyncCount(3), startsWith(base.pendingSyncCount(3)));
    expect(long.signOutSyncing(3), startsWith(base.signOutSyncing(3)));
    expect(
      long.updateRequiredVersions('0.1.0', '0.2.0'),
      startsWith(base.updateRequiredVersions('0.1.0', '0.2.0')),
    );
    expect(
      long.signOutPendingTitle(3),
      startsWith(base.signOutPendingTitle(3)),
    );
  });

  for (final locale in AppLocalizations.supportedLocales) {
    for (final layout in _layouts) {
      group('$locale, ${layout.name}, strings +40%', () {
        Future<void> pumpAt(
          WidgetTester tester, {
          required String location,
          FakeAuthService? auth,
          FakeConsentRepository? consent,
          FakeHouseholdRepository? households,
          MemoryPendingChangesRepository? pendingChanges,
          FakeHomeScreenHintService? homeScreenHint,
          LedgerBackend? ledger,
          bool settle = true,
        }) async {
          await pumpAuthApp(
            tester,
            ledger: ledger,
            auth: auth ?? FakeAuthService.signedIn(),
            consent: consent,
            households: households,
            pendingChanges: pendingChanges,
            homeScreenHint: homeScreenHint,
            location: location,
            locale: locale,
            size: layout.size,
            textScale: layout.textScale,
            longText: true,
            settle: settle,
          );
          if (!settle) await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
        }

        testWidgets('splash', (tester) async {
          await pumpAt(
            tester,
            location: '/home',
            auth: FakeAuthService.loading(),
            settle: false,
          );
          expect(find.byType(SplashScreen), findsOneWidget);
        });

        for (final (path, screen) in [
          ('/sign-in', SignInScreen),
          ('/sign-in/email', EmailSignInScreen),
          ('/sign-in/create', CreateAccountScreen),
          ('/sign-in/reset', ResetPasswordScreen),
        ]) {
          testWidgets('$screen', (tester) async {
            await pumpAt(
              tester,
              location: '/sign-in',
              auth: FakeAuthService.signedOut(),
            );
            // Opened from S1, as the user does: a deep link to an email
            // screen lands on S1.
            routerOf(tester).go(path);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.byType(screen), findsOneWidget);
          });
        }

        testWidgets('ConsentScreen', (tester) async {
          await pumpAt(
            tester,
            location: '/home',
            consent: FakeConsentRepository.none(),
          );
          expect(find.byType(ConsentScreen), findsOneWidget);
        });

        testWidgets('CreateHouseholdScreen (S3), with its offline error', (
          tester,
        ) async {
          final households = FakeHouseholdRepository.none()
            ..resultFor = (_) => const Err(NetworkRequiredFailure());
          await pumpAt(tester, location: '/home', households: households);
          expect(find.byType(CreateHouseholdScreen), findsOneWidget);
          await tester.enterText(find.byType(TextFormField), 'Nhà Minh');
          await tester.ensureVisible(find.byType(FilledButton));
          await tester.tap(find.byType(FilledButton));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(CreateHouseholdErrorBanner), findsOneWidget);
        });

        testWidgets(
          'S23 with its three groups and S21 down to the danger zone',
          (tester) async {
            await pumpAt(tester, location: '/household/household-settings');
            expect(find.byType(HouseholdSettingsBody), findsOneWidget);
            expect(tester.takeException(), isNull);
            await tester.drag(
              find.byType(SingleChildScrollView).first,
              const Offset(0, -2000),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            routerOf(tester).go('/household/members');
            await tester.pumpAndSettle();
            expect(find.byType(MembersScreenBody), findsOneWidget);
            final leave = find.byKey(const ValueKey('leave-household'));
            await tester.ensureVisible(leave);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(leave, findsOneWidget);
          },
        );

        testWidgets('InviteSheet (S21), with the invite made', (tester) async {
          await pumpAt(tester, location: '/household/members');
          final strings = lookupAppLocalizations(locale);
          // The "Tạo Lời mời" button is on the top bar (Story 4.18).
          await tester.tap(find.byKey(const ValueKey('members-invite')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(
            find.descendant(
              of: find.byType(InviteSheet),
              matching: find.text(lengthened(strings.roleEditor)),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final done = find.text(lengthened(strings.inviteDoneAction));
          await tester.ensureVisible(done);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(done.hitTestable(), findsOneWidget);
        });

        testWidgets('HomeScreenHintSheet (S5)', (tester) async {
          await pumpAt(
            tester,
            location: '/home',
            homeScreenHint: FakeHomeScreenHintService(),
          );
          expect(find.byType(HomeScreenHintSheet), findsOneWidget);
          final strings = lookupAppLocalizations(locale);
          final last = find.text(
            lengthened(strings.homeScreenHintWhyReminders),
          );
          await tester.ensureVisible(last);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(last.hitTestable(), findsOneWidget);
        });

        for (final isWeb in [false, true]) {
          testWidgets(
            'UpdateRequiredScreen (S7, ${isWeb ? 'web' : 'Android'})',
            (tester) async {
              await pumpAuthApp(
                tester,
                auth: FakeAuthService.signedIn(),
                featureFlags: FakeFeatureFlags.withMinVersion('99.0.0'),
                linkOpener: (_) async => false,
                isWeb: isWeb,
                location: '/home',
                locale: locale,
                size: layout.size,
                textScale: layout.textScale,
                longText: true,
              );
              expect(tester.takeException(), isNull);
              expect(find.byType(UpdateRequiredScreen), findsOneWidget);
              final strings = lookupAppLocalizations(locale);
              final action = find.text(
                lengthened(
                  isWeb
                      ? strings.updateRequiredActionWeb
                      : strings.updateRequiredActionAndroid,
                ),
              );
              await tester.ensureVisible(action);
              await tester.pumpAndSettle();
              await tester.tap(action);
              await tester.pumpAndSettle();
              // The longest content: the error line on Android, the tabs
              // reminder on web.
              final last = find.text(
                lengthened(
                  isWeb
                      ? strings.updateRequiredWebTabsHint
                      : strings.updateRequiredOpenFailed,
                ),
              );
              await tester.ensureVisible(last);
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(last.hitTestable(), findsOneWidget);
            },
          );
        }

        for (final pending in [0, 3]) {
          testWidgets('SignOutDialog, $pending pending', (tester) async {
            await pumpAt(
              tester,
              location: '/household/settings',
              pendingChanges: MemoryPendingChangesRepository(count: pending),
            );
            final strings = lookupAppLocalizations(locale);
            final row = find.text(lengthened(strings.signOutAction));
            await tester.ensureVisible(row);
            await tester.pumpAndSettle();
            await tester.tap(row);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.byType(SignOutDialog), findsOneWidget);
            if (pending > 0) {
              // Waiting for the sync: the longest content of S36.
              await tester.tap(
                find
                    .descendant(
                      of: find.byType(SignOutDialog),
                      matching: find.byType(TextButton),
                    )
                    .last,
              );
              await tester.pump(const Duration(milliseconds: 500));
              expect(tester.takeException(), isNull);
              expect(
                find.text(lengthened(strings.signOutSyncing(pending))),
                findsOneWidget,
              );
            }
          });
        }

        testWidgets('S24 and Home with money accounts, the hidden section '
            'open, then the reorder mode (Story 3.4)', (tester) async {
          final server = MemoryLedgerServer();
          seedGroup(server, accountGroup('G', name: 'Ngân hàng Việt Nam'));
          seedGroup(server, accountGroup('E', name: 'Trống', sortOrder: 1));
          seedAccount(
            server,
            account(
              'T',
              name: 'Techcombank chi nhánh Hà Nội',
              groupId: 'G',
              initialBalance: vnd(-1234567890),
            ).copyWith(includeInTotal: false),
          );
          seedAccount(
            server,
            account(
              'D',
              name: 'Thẻ ghi nợ Techcombank',
              type: AccountType.debitCard,
              linkedAccountId: 'T',
              groupId: 'G',
              sortOrder: 1,
            ),
          );
          seedAccount(
            server,
            account('M', name: 'Ví MoMo', hidden: true, groupId: 'G'),
          );
          final ledger = MemoryLedgerBackend(server);
          await pumpAt(tester, location: '/home', ledger: ledger);
          expect(find.byType(HomeBalances), findsOneWidget);
          // A group opens on a tap, with its cards at this size.
          final group = find.text('Ngân hàng Việt Nam');
          await tester.ensureVisible(group);
          await tester.tap(group);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          routerOf(tester).go('/accounts');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final strings = lookupAppLocalizations(locale);
          await tester.scrollUntilVisible(
            find.text(lengthened(strings.accountSectionHidden(1))),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(
            find.text(lengthened(strings.accountSectionHidden(1))),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // The owner's "+" and ⋮ are on the top bar, never scrolled away.
          await tester.tap(find.byKey(const ValueKey('money-accounts-menu')));
          await tester.pumpAndSettle();
          await tester.tap(find.text(lengthened(strings.moneyAccountsReorder)));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, 5000),
          );
          await tester.pumpAndSettle();
          expect(
            find.text(lengthened(strings.moneyAccountsReorderDone)),
            findsOneWidget,
          );
        });

        testWidgets('S29 with private accounts, the hidden section open, '
            'and S25 for a private account (Story 3.5)', (tester) async {
          final server = MemoryLedgerServer();
          seedPrivateAccount(
            server,
            account(
              'F',
              name: 'Quỹ chi tiêu nhà cho cả gia đình',
              type: AccountType.fund,
              visibility: const AccountVisibility.private(testMembershipId),
              initialBalance: vnd(-1234567890),
            ),
          );
          seedPrivateAccount(
            server,
            account(
              'A',
              name: 'Quỹ du lịch đã lưu trữ',
              type: AccountType.fund,
              visibility: const AccountVisibility.private(testMembershipId),
              hidden: true,
              sortOrder: 1,
            ),
          );
          final ledger = MemoryLedgerBackend(server);
          await pumpAt(tester, location: '/accounts/funds', ledger: ledger);
          expect(tester.takeException(), isNull);
          final strings = lookupAppLocalizations(locale);
          final archived = find.text(
            lengthened(strings.accountSectionHidden(1)),
          );
          await tester.scrollUntilVisible(
            archived,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(archived);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          routerOf(tester).go('/fund/new');
          await tester.pumpAndSettle();
          expect(find.byType(AccountFormScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
        });

        testWidgets('S30 with two levels, the hidden section open, the '
            'subcategories line, the reorder mode, and the category form '
            '(Story 3.6)', (tester) async {
          final server = MemoryLedgerServer();
          seedCategory(
            server,
            category('F', name: 'Ăn uống ngoài hàng với cả gia đình'),
          );
          seedCategory(
            server,
            category(
              'M',
              name: 'Đi chợ cuối tuần ở chợ đầu mối',
              parentId: 'F',
            ),
          );
          seedCategory(
            server,
            category('H', name: 'Nhà cửa', parentId: 'F', hidden: true),
          );
          final ledger = MemoryLedgerBackend(server);
          await pumpAt(
            tester,
            location: '/household/categories',
            ledger: ledger,
            households: FakeHouseholdRepository.owner(
              testHousehold(subcategoriesEnabled: false),
            ),
          );
          expect(tester.takeException(), isNull);
          final strings = lookupAppLocalizations(locale);
          final hidden = find.text(lengthened(strings.accountSectionHidden(1)));
          await tester.scrollUntilVisible(
            hidden,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(hidden);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, 5000),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(lengthened(strings.moneyAccountsReorder)));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          routerOf(tester).go('/category/edit/M');
          await tester.pumpAndSettle();
          expect(find.byType(CategoryFormScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
          routerOf(tester).go('/household/household-settings');
          await tester.pumpAndSettle();
          expect(find.byType(HouseholdSettingsBody), findsOneWidget);
          expect(tester.takeException(), isNull);
        });

        testWidgets('Home with the template row, S31 with templates, the '
            'template form on the transfer tab with its reason, and S11 from '
            'a template (Story 3.14)', (tester) async {
          final server = MemoryLedgerServer();
          seedAccount(
            server,
            account('W', name: 'Ví tiền mặt của cả gia đình'),
          );
          seedAccount(server, account('B', name: 'Tài khoản ngân hàng chính'));
          seedAccount(
            server,
            account('U', name: 'Tài khoản đô la Mỹ', initialBalance: usd(0)),
          );
          seedCategory(
            server,
            category('F', name: 'Đi chợ cuối tuần ở chợ đầu mối'),
          );
          seedTemplate(
            server,
            template(
              'T1',
              name: 'Đi chợ cuối tuần cho cả nhà ăn',
              amount: vnd(1234567890),
              accountId: 'W',
              categoryId: 'F',
            ),
          );
          seedTemplate(
            server,
            template(
              'T2',
              name: 'Rút tiền',
              kind: TransactionKind.transfer,
              accountId: 'B',
              // Another currency: the transfer tab shows its reason.
              toAccountId: 'U',
              sortOrder: 1,
            ),
          );
          await pumpAt(
            tester,
            location: '/home',
            ledger: MemoryLedgerBackend(server),
          );
          final chip = find.byKey(const ValueKey('template-chip-T1'));
          await tester.scrollUntilVisible(
            chip,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          routerOf(tester).go('/transaction/new/expense?template=T1');
          await tester.pumpAndSettle();
          expect(find.byType(RecordFormScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
          for (final location in [
            '/household/templates',
            '/template/edit/T2',
            '/template/new',
          ]) {
            routerOf(tester).go(location);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: location);
            if (location == '/template/edit/T2') {
              expect(
                find.byKey(const ValueKey('template-form-save-reason')),
                findsOneWidget,
              );
            }
          }
          expect(find.byType(TemplateFormScreen), findsOneWidget);
        });

        testWidgets('S32 with rules and the recurring rule form on the '
            'transfer tab and editing (Story 8.1)', (tester) async {
          final server = MemoryLedgerServer();
          seedAccount(
            server,
            account('W', name: 'Ví tiền mặt của cả gia đình'),
          );
          seedAccount(server, account('B', name: 'Tài khoản ngân hàng chính'));
          seedCategory(
            server,
            category('F', name: 'Học phí trường quốc tế cho cả hai bé'),
          );
          seedRecurringRule(
            server,
            recurringRule(
              'R1',
              amount: vnd(1234567890),
              accountId: 'W',
              categoryId: 'F',
              interval: 999,
              showMode: RecurrenceShowMode.fromPeriodStart,
            ),
          );
          seedRecurringRule(
            server,
            recurringRule(
              'R2',
              kind: TransactionKind.transfer,
              accountId: 'B',
              toAccountId: 'W',
              startOn: CalendarDay(2026, 2, 10),
            ),
          );
          await pumpAt(
            tester,
            location: '/household/recurring',
            ledger: MemoryLedgerBackend(server),
          );
          expect(tester.takeException(), isNull);
          for (final location in [
            '/recurring/edit/R1',
            '/recurring/edit/R2',
            '/recurring/new',
          ]) {
            routerOf(tester).go(location);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: location);
          }
          expect(find.byType(RecurringFormScreen), findsOneWidget);
        });

        testWidgets('S25 for a debit card, with its field errors '
            '(Story 3.4)', (tester) async {
          final server = MemoryLedgerServer();
          seedAccount(server, account('T', name: 'Techcombank'));
          await pumpAt(
            tester,
            location: '/money-account/new',
            ledger: MemoryLedgerBackend(server),
          );
          expect(find.byType(AccountFormScreen), findsOneWidget);
          final strings = lookupAppLocalizations(locale);
          await tester.tap(find.byKey(const ValueKey('account-form-type')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.text(lengthened(strings.accountTypeDebitCard)).last,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.ensureVisible(
            find.byKey(const ValueKey('account-form-save')),
          );
          await tester.tap(find.byKey(const ValueKey('account-form-save')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.text(lengthened(strings.accountFormNameEmpty)),
            findsOneWidget,
          );
        });

        testWidgets('S11 with the reason under "Lưu", the keypad hidden, '
            'and the category picker (Story 3.8)', (tester) async {
          final server = MemoryLedgerServer();
          seedAccount(server, account('T', name: 'Techcombank'));
          seedCategory(
            server,
            category('F', name: 'Ăn uống ngoài hàng với cả gia đình'),
          );
          seedCategory(
            server,
            category(
              'M',
              name: 'Đi chợ cuối tuần ở chợ đầu mối',
              parentId: 'F',
            ),
          );
          seedCategory(server, category('L', name: 'Đi lại', sortOrder: 1));
          await pumpAt(
            tester,
            location: '/transaction/new/expense',
            ledger: MemoryLedgerBackend(server),
          );
          expect(find.byType(RecordFormScreen), findsOneWidget);
          expect(
            find.byKey(const ValueKey('record-form-save-reason')),
            findsOneWidget,
          );
          final hide = find.byKey(const ValueKey('record-form-hide-keypad'));
          await tester.ensureVisible(hide);
          await tester.pumpAndSettle();
          await tester.tap(hide);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final field = find.byKey(const ValueKey('record-form-category'));
          await tester.ensureVisible(field);
          await tester.pumpAndSettle();
          await tester.tap(field);
          await tester.pumpAndSettle();
          expect(find.byType(CategoryPickerSheet), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const ValueKey('category-picker-F')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });

        testWidgets('S11 with the note suggestions open (Story 3.15)', (
          tester,
        ) async {
          final server = MemoryLedgerServer();
          seedAccount(server, account('T', name: 'Techcombank'));
          seedCategory(server, category('L', name: 'Đi lại'));
          const long =
              'Đi chợ Big C Thăng Long mua đồ ăn cả tuần cho gia đình, '
              'sữa cho Bin và rau cho bữa tối cuối tuần';
          const notes = [long, 'Đi chợ', 'Chợ đêm', 'Học phí Bin'];
          for (final (index, note) in notes.indexed) {
            seedTransaction(
              server,
              expense(
                'N$index',
                amount: vnd(10000),
                account: owned('T'),
                categoryId: 'L',
                note: note,
              ),
            );
          }
          await pumpAt(
            tester,
            location: '/transaction/new/expense',
            ledger: MemoryLedgerBackend(server),
          );
          // The background task gathers the notes of the ledger.
          await tester.pump(const Duration(seconds: 3));
          await tester.pumpAndSettle();
          final note = find.byKey(const ValueKey('record-form-note'));
          await tester.ensureVisible(note);
          await tester.pumpAndSettle();
          await tester.enterText(note, 'chợ');
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('record-note-suggestions')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('note-suggestion-2')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        });

        testWidgets('S11 on the transfer tab with the fee open, and the '
            'Đích picker with the source off (Story 3.9)', (tester) async {
          final server = MemoryLedgerServer();
          seedAccount(server, account('T', name: 'Techcombank'));
          seedAccount(
            server,
            account('M', name: 'Ví MoMo của cả nhà', sortOrder: 1),
          );
          seedCategory(server, category('P', name: 'Phí'));
          seedTransaction(
            server,
            expense(
              'last',
              amount: vnd(1000),
              account: owned('T'),
              categoryId: 'P',
              createdBy: testUser.uid,
            ),
          );
          await pumpAt(
            tester,
            location: '/transaction/new/transfer',
            ledger: MemoryLedgerBackend(server),
          );
          expect(find.byType(RecordFormScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
          final hide = find.byKey(const ValueKey('record-form-hide-keypad'));
          await tester.ensureVisible(hide);
          await tester.pumpAndSettle();
          await tester.tap(hide);
          await tester.pumpAndSettle();
          final fee = find.byKey(const ValueKey('record-form-fee'));
          await tester.ensureVisible(fee);
          await tester.pumpAndSettle();
          await tester.tap(fee);
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('record-form-fee-amount')),
            '3300',
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final to = find.byKey(const ValueKey('record-form-to'));
          await tester.ensureVisible(to);
          await tester.pumpAndSettle();
          await tester.tap(to);
          await tester.pumpAndSettle();
          expect(find.byType(AccountPickerSheet), findsOneWidget);
          expect(tester.takeException(), isNull);
        });

        testWidgets('S13, S12 (an expense, a transfer with a fee) and Home '
            'with recent transactions (Story 3.10)', (tester) async {
          final server = MemoryLedgerServer();
          for (final account in [
            ...bookAccounts,
            account(
              'long',
              name: 'Tài khoản tiết kiệm Techcombank chi nhánh Hà Nội',
            ),
          ]) {
            seedAccount(server, account);
          }
          for (final category in bookCategories) {
            seedCategory(server, category);
          }
          const note =
              'Đi chợ cuối tuần mua rau, thịt, cá và trái cây cho cả nhà';
          for (final transaction in [
            (bookExpense as Expense).copyWith(note: note),
            bookIncome,
            (bookTransfer as Transfer).copyWith(to: owned('long')),
            bookFee,
            expense(
              'big',
              amount: vnd(-123456789000),
              categoryId: bookMarketId,
              account: owned('long'),
              occurredOn: bookToday,
              occurredAt: localAt(bookToday, 7),
              origin: TransactionOrigin.adjustment,
            ),
          ]) {
            seedTransaction(server, transaction);
          }
          final ledger = MemoryLedgerBackend(server);
          final pending = MemoryPendingChangesRepository()
            ..setPendingIds(testHouseholdId, {'tx-chi', 'big'});

          // Scrolls to the end; whether a transaction row was built on
          // the way.
          Future<bool> scrollThrough() async {
            final scrollable = find.byType(Scrollable).first;
            var sawRow = false;
            for (var i = 0; i < 12; i++) {
              sawRow |= find.byType(TransactionRow).evaluate().isNotEmpty;
              await tester.drag(scrollable, const Offset(0, -300));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
            return sawRow;
          }

          await pumpAt(
            tester,
            location: '/book',
            ledger: ledger,
            pendingChanges: pending,
          );
          expect(await scrollThrough(), isTrue);

          for (final id in ['tx-chi', 'tx-ck', 'big']) {
            routerOf(tester).go('/book/transaction/$id');
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byType(TransactionDetailView),
              findsOneWidget,
              reason: id,
            );
            // Story 19.4: the bottom action bar keeps "Sửa" and "Xoá" on
            // screen, side by side or (at 200%) one above the other.
            for (final key in const [
              ValueKey('transaction-detail-edit'),
              ValueKey('transaction-detail-delete'),
            ]) {
              expect(find.byKey(key), findsOneWidget, reason: '$id $key');
              final rect = tester.getRect(find.byKey(key));
              expect(rect.left, greaterThanOrEqualTo(0), reason: '$id $key');
              expect(
                rect.right,
                lessThanOrEqualTo(layout.size.width),
                reason: '$id $key',
              );
              expect(
                rect.bottom,
                lessThanOrEqualTo(layout.size.height),
                reason: '$id $key',
              );
            }
            await scrollThrough();
          }

          routerOf(tester).go('/home');
          await tester.pumpAndSettle();
          expect(await scrollThrough(), isTrue);
        });

        testWidgets('S13 "Lịch" (the grid, or the list by week at 200%), '
            '"Tuần" and "Tháng" (Story 4.3), "Tổng kết" (Story 4.4) and '
            '"Khoảng báo cáo" (Story 4.2)', (tester) async {
          final server = MemoryLedgerServer();
          for (final account in bookAccounts) {
            seedAccount(server, account);
          }
          for (final category in bookCategories) {
            seedCategory(server, category);
          }
          for (final transaction in [
            bookExpense,
            bookIncome,
            bookTransfer,
            bookFee,
            expense(
              'big',
              amount: vnd(123456789000),
              categoryId: bookMarketId,
              account: owned(bookWalletId),
              occurredOn: bookYesterday,
              occurredAt: localAt(bookYesterday, 7),
            ),
          ]) {
            seedTransaction(server, transaction);
          }
          await pumpAt(
            tester,
            location: '/book',
            ledger: MemoryLedgerBackend(server),
          );
          Future<void> scrollThrough() async {
            final scrollable = find.byType(Scrollable).first;
            for (var i = 0; i < 8; i++) {
              await tester.drag(scrollable, const Offset(0, -300));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
            await tester.drag(scrollable, const Offset(0, 5000));
            await tester.pumpAndSettle();
          }

          for (final view in ['calendar', 'week', 'month', 'summary']) {
            final segment = find.byKey(ValueKey('book-view-$view'));
            // Into view sideways, then the book back at its top, under
            // the top bar.
            await tester.ensureVisible(segment);
            await tester.pumpAndSettle();
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, 5000),
            );
            await tester.pumpAndSettle();
            await tester.tap(segment);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: view);
            if (view == 'calendar') {
              expect(
                find.byKey(
                  ValueKey(
                    layout.textScale >= 1.75
                        ? 'book-calendar-list'
                        : 'book-calendar',
                  ),
                ),
                findsOneWidget,
              );
            }
            if (view == 'week' || view == 'month') {
              final rows = find.byKey(ValueKey('book-$view-rows'));
              expect(rows, findsOneWidget, reason: view);
              // The rows come below the header: built once scrolled to.
              for (
                var i = 0;
                i < 10 && find.byType(PeriodRow).evaluate().isEmpty;
                i++
              ) {
                await tester.drag(
                  find.byType(Scrollable).first,
                  const Offset(0, -300),
                );
                await tester.pumpAndSettle();
              }
              expect(find.byType(PeriodRow), findsWidgets, reason: view);
              expect(tester.takeException(), isNull, reason: view);
              await tester.drag(
                find.byType(Scrollable).first,
                const Offset(0, 5000),
              );
              await tester.pumpAndSettle();
            }
            if (view == 'summary') {
              // The block of the expense by account, with its total, below
              // the header.
              await tester.scrollUntilVisible(
                find.byKey(const ValueKey('book-summary-expense-total')),
                300,
                scrollable: find.byType(Scrollable).first,
              );
              expect(
                find.byKey(const ValueKey('book-summary-accounts')),
                findsOneWidget,
              );
              expect(
                find.byKey(
                  const ValueKey('book-summary-account-$bookWalletId'),
                ),
                findsOneWidget,
              );
              expect(tester.takeException(), isNull, reason: view);
              await tester.drag(
                find.byType(Scrollable).first,
                const Offset(0, 5000),
              );
              await tester.pumpAndSettle();
            }
            await scrollThrough();
          }
          await tester.tap(find.byKey(const ValueKey('book-period-label')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('book-range-custom')),
            findsOneWidget,
          );
        });

        testWidgets('S16 "Báo cáo" by category: a row open, the table, Thu '
            'and "Khoảng báo cáo" (Story 4.6)', (tester) async {
          final server = MemoryLedgerServer();
          for (final account in bookAccounts) {
            seedAccount(server, account);
          }
          for (final category in bookCategories) {
            seedCategory(server, category);
          }
          for (final transaction in [
            bookExpense,
            bookIncome,
            bookTransfer,
            bookFee,
            expense(
              'big',
              amount: vnd(123456789000),
              categoryId: bookMarketId,
              account: owned(bookWalletId),
              occurredOn: bookYesterday,
              occurredAt: localAt(bookYesterday, 7),
            ),
          ]) {
            seedTransaction(server, transaction);
          }
          await pumpAt(
            tester,
            location: '/reports',
            ledger: MemoryLedgerBackend(server),
          );
          final body = find.byKey(const ValueKey('reports-body'));
          Future<void> scrollThrough() async {
            for (var i = 0; i < 10; i++) {
              await tester.drag(body, const Offset(0, -300));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
            await tester.drag(body, const Offset(0, 5000));
            await tester.pumpAndSettle();
          }

          // The long lists are lazy: scroll from the top until [finder] is
          // built.
          Future<void> reveal(Finder finder) async {
            if (finder.evaluate().isNotEmpty) return;
            final scrollable = find
                .descendant(of: body, matching: find.byType(Scrollable))
                .first;
            tester.state<ScrollableState>(scrollable).position.jumpTo(0);
            await tester.pump();
            await tester.scrollUntilVisible(
              finder,
              300,
              scrollable: scrollable,
            );
          }

          Future<void> tap(Finder finder) async {
            await reveal(finder);
            await Scrollable.ensureVisible(
              tester.element(finder),
              alignment: 0.5,
            );
            await tester.pumpAndSettle();
            await tester.tap(finder);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          expect(find.byType(ReportsBody), findsOneWidget);
          await reveal(
            find.byKey(const ValueKey('reports-category-$bookFoodId')),
          );
          expect(
            find.byKey(const ValueKey('reports-category-$bookFoodId')),
            findsOneWidget,
          );
          await tap(find.byKey(const ValueKey('reports-category-$bookFoodId')));
          expect(
            find.byKey(
              const ValueKey('reports-subcategory-$bookFoodId-$bookMarketId'),
            ),
            findsOneWidget,
          );
          await scrollThrough();
          await tap(find.byKey(const ValueKey('reports-chart-toggle')));
          expect(
            find.byKey(const ValueKey('reports-chart-table')),
            findsOneWidget,
          );
          await scrollThrough();
          await tap(find.byKey(const ValueKey('reports-kind-income')));
          await reveal(
            find.byKey(const ValueKey('reports-category-$bookSalaryId')),
          );
          expect(
            find.byKey(const ValueKey('reports-category-$bookSalaryId')),
            findsOneWidget,
          );
          await scrollThrough();
          await tap(find.byKey(const ValueKey('reports-period-label')));
          expect(
            find.byKey(const ValueKey('reports-range-custom')),
            findsOneWidget,
          );
        });

        testWidgets('S18 "Ngân sách" (Story 4.16): "Sửa" at the end of the '
            'period row, the total, the note and the rows', (tester) async {
          final server = MemoryLedgerServer();
          for (final account in bookAccounts) {
            seedAccount(server, account);
          }
          for (final category in bookCategories) {
            seedCategory(server, category);
          }
          seedTransaction(
            server,
            expense(
              'big',
              amount: vnd(123456789000),
              categoryId: bookMarketId,
              account: owned(bookWalletId),
              occurredOn: bookToday,
              occurredAt: localAt(bookToday, 7),
            ),
          );
          seedBudget(server, budget(bookFoodId, '2026-11'));
          await pumpAt(
            tester,
            location: '/reports',
            ledger: MemoryLedgerBackend(server),
          );
          await tester.tap(find.byKey(const ValueKey('reports-tab-budget')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('budget-edit')), findsOneWidget);
          expect(find.byKey(const ValueKey('scope-note')), findsOneWidget);
          final body = find.byKey(const ValueKey('reports-body'));
          for (var i = 0; i < 10; i++) {
            await tester.drag(body, const Offset(0, -300));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
          await tester.drag(body, const Offset(0, 5000));
          await tester.pumpAndSettle();
          await toggleReportsAdjustments(tester);
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('period-card-note')),
            findsOneWidget,
          );
        });

        testWidgets('S16 "Báo cáo" by account and by fund, adjustments left '
            'out (Story 4.7)', (tester) async {
          const fundId = 'acc-fund';
          final server = MemoryLedgerServer();
          for (final account in [
            ...bookAccounts,
            account(
              fundId,
              name: 'Quỹ tiết kiệm mua nhà của cả gia đình',
              type: AccountType.fund,
            ),
          ]) {
            seedAccount(server, account);
          }
          for (final category in bookCategories) {
            seedCategory(server, category);
          }
          for (final transaction in [
            bookExpense,
            bookIncome,
            bookTransfer,
            bookFee,
            expense(
              'big',
              amount: vnd(123456789000),
              categoryId: bookMarketId,
              account: owned(fundId),
              occurredOn: bookYesterday,
              occurredAt: localAt(bookYesterday, 7),
            ),
            transfer(
              'fund-in',
              amount: vnd(987654321000),
              from: owned(bookBankId),
              to: owned(fundId),
              occurredOn: bookYesterday,
              occurredAt: localAt(bookYesterday, 8),
            ),
            income(
              'adjust',
              amount: vnd(50000),
              categoryId: bookSalaryId,
              account: owned(bookWalletId),
              occurredOn: bookYesterday,
              occurredAt: localAt(bookYesterday, 9),
              origin: TransactionOrigin.adjustment,
            ),
          ]) {
            seedTransaction(server, transaction);
          }
          await pumpAt(
            tester,
            location: '/reports',
            ledger: MemoryLedgerBackend(server),
          );
          final body = find.byKey(const ValueKey('reports-body'));
          Future<void> scrollThrough() async {
            for (var i = 0; i < 10; i++) {
              await tester.drag(body, const Offset(0, -300));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
            await tester.drag(body, const Offset(0, 5000));
            await tester.pumpAndSettle();
          }

          // The long lists are lazy: scroll from the top until [finder] is
          // built.
          Future<void> reveal(Finder finder) async {
            if (finder.evaluate().isNotEmpty) return;
            final scrollable = find
                .descendant(of: body, matching: find.byType(Scrollable))
                .first;
            tester.state<ScrollableState>(scrollable).position.jumpTo(0);
            await tester.pump();
            await tester.scrollUntilVisible(
              finder,
              300,
              scrollable: scrollable,
            );
          }

          Future<void> tap(Finder finder) async {
            await reveal(finder);
            await Scrollable.ensureVisible(
              tester.element(finder),
              alignment: 0.5,
            );
            await tester.pumpAndSettle();
            await tester.tap(finder);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          await toggleReportsAdjustments(tester);
          expect(
            find.byKey(const ValueKey('period-card-note')),
            findsOneWidget,
          );
          await tap(find.byKey(const ValueKey('reports-breakdown-account')));
          await reveal(find.byKey(const ValueKey('reports-account-$fundId')));
          expect(
            find.byKey(const ValueKey('reports-account-$fundId')),
            findsOneWidget,
          );
          await scrollThrough();
          await tap(find.byKey(const ValueKey('reports-chart-toggle')));
          expect(
            find.byKey(const ValueKey('reports-chart-table')),
            findsOneWidget,
          );
          await scrollThrough();
          await tap(find.byKey(const ValueKey('reports-breakdown-fund')));
          expect(
            find.byKey(const ValueKey('reports-fund-$fundId')),
            findsOneWidget,
          );
          await scrollThrough();
          await tap(find.byKey(const ValueKey('reports-breakdown-creator')));
          await reveal(find.byKey(const ValueKey('reports-creator-test-uid')));
          expect(
            find.byKey(const ValueKey('reports-creator-test-uid')),
            findsOneWidget,
          );
          await scrollThrough();
        });

        testWidgets('S13 "Ngày" searched and filtered on every chip, a '
            'filter sheet, and no match (Story 4.5)', (tester) async {
          final server = MemoryLedgerServer();
          for (final account in [
            ...bookAccounts,
            account(
              'long',
              name: 'Tài khoản tiết kiệm Techcombank chi nhánh Hà Nội',
            ),
          ]) {
            seedAccount(server, account);
          }
          for (final category in bookCategories) {
            seedCategory(server, category);
          }
          seedEvent(server, event('ev-long', name: 'Đám cưới Hà và Nam'));
          for (final transaction in [
            (bookExpense as Expense).copyWith(tags: ['Gia đình']),
            bookIncome,
            (bookTransfer as Transfer).copyWith(to: owned('long')),
            bookFee,
          ]) {
            seedTransaction(server, transaction);
          }
          await pumpAt(
            tester,
            location: '/book',
            ledger: MemoryLedgerBackend(server),
          );
          ProviderScope.containerOf(tester.element(find.byType(BookBody)))
              .read(bookFilterProvider.notifier)
            ..setAccounts({'long', bookBankId}, {AccountType.fund})
            ..setCategories({bookFoodId})
            ..setCreators({'uid-lan', 'test-uid'})
            ..setTags({'Gia đình'})
            ..setEventIds({'ev-long'})
            ..setKinds({TransactionKind.expense, TransactionKind.income})
            ..setDays(
              DayRange(CalendarDay(2026, 11, 10), CalendarDay(2026, 11, 28)),
            );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // Scrolls the row of chips (only) to [chip].
          Future<void> revealChip(Finder chip) async {
            final element = tester.element(chip);
            await Scrollable.of(element).position
                .ensureVisible(element.renderObject!, alignment: 0.5);
            await tester.pumpAndSettle();
          }

          for (final field in BookFilterField.values) {
            await revealChip(find.byKey(ValueKey('book-filter-${field.name}')));
            expect(tester.takeException(), isNull, reason: field.name);
          }
          // The sheet of the categories, parents and subcategories.
          final categories = find.byKey(
            const ValueKey('book-filter-categories'),
          );
          await revealChip(categories);
          await tester.tap(categories);
          await tester.pumpAndSettle();
          expect(find.byType(BookFilterSheet), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const ValueKey('book-filter-done')));
          await tester.pumpAndSettle();
          // The filter sheet: a row for each field, every one whole.
          await tester.tap(find.byKey(const ValueKey('book-filter-button')));
          await tester.pumpAndSettle();
          expect(find.byType(BookFilterListSheet), findsOneWidget);
          expect(tester.takeException(), isNull);
          final sheetDone = find.byKey(
            const ValueKey('book-filter-sheet-done'),
          );
          await tester.ensureVisible(sheetDone);
          await tester.pumpAndSettle();
          await tester.tap(sheetDone);
          await tester.pumpAndSettle();
          // No match: the card at 0 and the empty state, below the header.
          await tester.tap(find.byKey(const ValueKey('book-search-button')));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('book-search')),
            'không có ghi chú nào như thế này',
          );
          await tester.pumpAndSettle();
          await scrollBookTo(
            tester,
            find.byKey(const ValueKey('book-no-match')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });

        testWidgets('S24 with the net worth chart open and the top bar menu '
            '(Story 4.18)', (tester) async {
          final server = MemoryLedgerServer();
          seedGroup(server, accountGroup('G', name: 'Ngân hàng Việt Nam'));
          seedAccount(
            server,
            account(
              'T',
              name: 'Techcombank chi nhánh Hà Nội',
              groupId: 'G',
              initialBalance: vnd(-1234567890),
            ),
          );
          seedTransaction(
            server,
            income(
              'old',
              amount: vnd(1000),
              account: owned('T'),
              occurredOn: CalendarDay(2026, 9, 10),
            ),
          );
          await pumpAt(
            tester,
            location: '/accounts',
            ledger: MemoryLedgerBackend(server),
          );
          expect(tester.takeException(), isNull);
          // "+" and ⋮ stay on the bar.
          final screen = tester.getRect(find.byType(Scaffold).first);
          for (final key in ['money-accounts-create', 'money-accounts-menu']) {
            final button = find.byKey(ValueKey(key));
            expect(screen.contains(tester.getCenter(button)), isTrue);
          }
          await tester.tap(find.byKey(const ValueKey('net-worth-row')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('net-worth-lines')), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('net-worth-toggle')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const ValueKey('money-accounts-menu')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });

        testWidgets('S34 choice sheets: language, theme and text size '
            '(Story 4.18)', (tester) async {
          await pumpAt(tester, location: '/household/settings');
          for (final key in [
            'settings-language',
            'settings-theme',
            'settings-text-size',
          ]) {
            final row = find.byKey(ValueKey(key));
            // Centred, clear of the translucent bars.
            await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
            await tester.pumpAndSettle();
            await tester.tap(row);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.byType(SettingsChoiceRow), findsWidgets);
            await tester.tap(find.byType(SettingsChoiceRow).first);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        });

        testWidgets('S26 by day, by period and by year, and the balance '
            'adjustment with a difference (Story 3.13)', (tester) async {
          final server = MemoryLedgerServer();
          for (final account in [
            ...bookAccounts,
            account(
              'long',
              name: 'Tài khoản tiết kiệm Techcombank chi nhánh Hà Nội',
              initialBalance: vnd(-1234567890),
            ).copyWith(hidden: true, includeInTotal: false),
          ]) {
            seedAccount(server, account);
          }
          for (final category in bookCategories) {
            seedCategory(server, category);
          }
          for (final transaction in [
            bookExpense,
            bookIncome,
            (bookTransfer as Transfer).copyWith(from: owned('long')),
            (bookFee as Expense).copyWith(account: owned('long')),
            expense(
              'big',
              amount: vnd(-123456789000),
              categoryId: bookMarketId,
              account: owned('long'),
              occurredOn: bookToday,
              occurredAt: localAt(bookToday, 7),
              origin: TransactionOrigin.adjustment,
            ),
          ]) {
            seedTransaction(server, transaction);
          }
          await pumpAt(
            tester,
            location: '/accounts/long',
            ledger: MemoryLedgerBackend(server),
          );
          expect(find.byType(AccountDetailBody), findsOneWidget);
          // "Sửa" and ⋮ stay on the bar, and the menu opens.
          final screen = tester.getRect(find.byType(Scaffold).first);
          for (final key in ['account-detail-edit', 'account-detail-menu']) {
            expect(
              screen.contains(tester.getCenter(find.byKey(ValueKey(key)))),
              isTrue,
            );
          }
          await tester.tap(find.byKey(const ValueKey('account-detail-menu')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tapAt(const Offset(5, 400));
          await tester.pumpAndSettle();
          final list = find.descendant(
            of: find.byType(AccountDetailBody),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          );
          for (final mode in ['month', 'year']) {
            // From the top, where the switcher is.
            await tester.fling(list.first, const Offset(0, 3000), 3000);
            await tester.pumpAndSettle();
            final switcher = find.byKey(ValueKey('account-detail-mode-$mode'));
            await tester.ensureVisible(switcher);
            // ensureVisible puts it at the very top, under the top bar.
            await tester.drag(list.first, const Offset(0, 150));
            await tester.pumpAndSettle();
            await tester.tap(switcher);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            for (var i = 0; i < 6; i++) {
              await tester.drag(list.first, const Offset(0, -300));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
          }

          routerOf(tester).go('/money-account/adjust/long');
          await tester.pumpAndSettle();
          expect(find.byType(BalanceAdjustmentScreen), findsOneWidget);
          await typeOnKeypad(tester, '−987654321');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('balance-adjustment-difference')),
            findsOneWidget,
          );
        });

        testWidgets('the delete dialog of S25 and S28 with a blocked card '
            '(Story 3.16)', (tester) async {
          final server = MemoryLedgerServer();
          for (final item in [
            account(
              'T',
              name: 'Tài khoản tiết kiệm Techcombank chi nhánh Hà Nội',
            ),
            account(
              'D',
              name: 'Thẻ ghi nợ Techcombank chi nhánh Hà Nội',
              type: AccountType.debitCard,
              linkedAccountId: 'T',
            ),
            account('V', name: 'Vietcombank chi nhánh Thành phố Hồ Chí Minh'),
            account(
              'N',
              name: 'Ngân hàng đã xoá chi nhánh Đà Nẵng',
              deletedAt: DateTime.utc(2026, 11, 20, 12),
            ),
            account(
              'C',
              name: 'Thẻ ghi nợ của ngân hàng đã xoá chi nhánh Đà Nẵng',
              type: AccountType.debitCard,
              linkedAccountId: 'N',
              deletedAt: DateTime.utc(2026, 11, 20, 12),
            ),
          ]) {
            seedAccount(server, item);
          }
          for (final transaction in [
            transfer('t1', amount: vnd(5000), from: owned('T'), to: owned('V')),
            expense('d1', amount: vnd(5000), account: owned('D')),
          ]) {
            seedTransaction(server, transaction);
          }
          await pumpAt(
            tester,
            location: '/money-account/edit/T',
            ledger: MemoryLedgerBackend(server),
          );
          final delete = find.byKey(const ValueKey('account-form-delete'));
          await tester.ensureVisible(delete);
          await tester.pumpAndSettle();
          await tester.tap(delete);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('account-delete-impact')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const ValueKey('account-delete-cancel')));
          await tester.pumpAndSettle();

          // "Chuyển thành Tài khoản riêng" of an account without a card.
          routerOf(tester).go('/accounts');
          await tester.pumpAndSettle();
          routerOf(tester).go('/money-account/edit/V');
          await tester.pumpAndSettle();
          final toPrivate = find.byKey(
            const ValueKey('account-form-to-private'),
          );
          await tester.ensureVisible(toPrivate);
          await tester.pumpAndSettle();
          await tester.tap(toPrivate);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('account-to-private-confirm')),
            findsOneWidget,
          );
          await tester.tap(
            find
                .descendant(
                  of: find.byType(ConfirmDialog),
                  matching: find.byType(TextButton),
                )
                .first,
          );
          await tester.pumpAndSettle();

          routerOf(tester).go('/money-account/deleted');
          await tester.pumpAndSettle();
          expect(find.byType(DeletedAccountsScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('deleted-account-blocked-C')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          expect(tester.takeException(), isNull);
        });

        testWidgets('the delete category dialog and screen (Story 3.18)', (
          tester,
        ) async {
          final server = MemoryLedgerServer();
          seedAccount(server, account('A'));
          for (final item in [
            category(
              'P',
              name: 'Danh mục cha có tên rất dài để thử xuống dòng',
            ),
            category(
              'K1',
              name: 'Danh mục con thứ nhất cũng có tên khá dài',
              parentId: 'P',
            ),
            category('E', name: 'Danh mục trống không có Giao dịch nào cả'),
            category('R', name: 'Danh mục nhận có tên dài để thử xuống dòng'),
          ]) {
            seedCategory(server, item);
          }
          seedTransaction(
            server,
            expense('x1', amount: vnd(5000), categoryId: 'K1'),
          );
          await pumpAt(
            tester,
            location: '/category/edit/E',
            ledger: MemoryLedgerBackend(server),
          );
          final delete = find.byKey(const ValueKey('category-form-delete'));
          await tester.ensureVisible(delete);
          await tester.pumpAndSettle();
          await tester.tap(delete);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('category-delete-confirm')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const ValueKey('category-delete-cancel')),
          );
          await tester.pumpAndSettle();

          routerOf(tester).go('/category/delete/P');
          await tester.pumpAndSettle();
          expect(find.byType(DeleteCategoryScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
          final target = find.byKey(const ValueKey('category-delete-target'));
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.ensureVisible(
            find.byKey(const ValueKey('category-delete-choice-R')),
          );
          await tester.tap(
            find.byKey(const ValueKey('category-delete-choice-R')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('category-delete-submit')),
            findsOneWidget,
          );
        });

        testWidgets('S11 editing a transfer with a fee, S12 of a deleted '
            'transaction and the trash (Story 3.11)', (tester) async {
          final server = MemoryLedgerServer();
          for (final account in [
            ...bookAccounts,
            account(
              'long',
              name: 'Tài khoản tiết kiệm Techcombank chi nhánh Hà Nội',
            ),
          ]) {
            seedAccount(server, account);
          }
          for (final category in bookCategories) {
            seedCategory(server, category);
          }
          const note =
              'Đi chợ cuối tuần mua rau, thịt, cá và trái cây cho cả nhà';
          final deletedAt = testNow.toUtc().subtract(const Duration(hours: 1));
          final feeId = transferFeeId('tx-ck');
          for (final transaction in [
            (bookExpense as Expense).copyWith(note: note, deletedAt: deletedAt),
            bookIncome,
            (bookTransfer as Transfer).copyWith(to: owned('long')),
            (bookFee as Expense).copyWith(id: feeId),
            (bookTransfer as Transfer).copyWith(
              id: 'tx-ck-2',
              to: owned('long'),
              amount: vnd(123456789000),
              deletedAt: deletedAt,
            ),
            (bookFee as Expense).copyWith(
              id: transferFeeId('tx-ck-2'),
              feeOf: 'tx-ck-2',
              deletedAt: deletedAt,
            ),
          ]) {
            seedTransaction(server, transaction);
          }
          await pumpAt(
            tester,
            location: '/transaction/edit/tx-ck',
            ledger: MemoryLedgerBackend(server),
          );
          expect(find.byType(RecordFormScreen), findsOneWidget);
          expect(
            find.byKey(const ValueKey('record-form-kind-locked')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          final hide = find.byKey(const ValueKey('record-form-hide-keypad'));
          await tester.ensureVisible(hide);
          await tester.pumpAndSettle();
          await tester.tap(hide);
          await tester.pumpAndSettle();
          final feeAmount = find.byKey(
            const ValueKey('record-form-fee-amount'),
          );
          await tester.ensureVisible(feeAmount);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final location in [
            '/book/transaction/tx-chi',
            '/household/trash',
          ]) {
            routerOf(tester).go(location);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: location);
            final scrollable = find.byType(Scrollable).first;
            for (var i = 0; i < 8; i++) {
              await tester.drag(scrollable, const Offset(0, -300));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull, reason: location);
            }
          }
          expect(
            find.byKey(const ValueKey('trash-restore-tx-ck-2')),
            findsOneWidget,
          );
        });

        testWidgets('S12 with its edit history, rows that say their sync, '
            'Home and the review (Story 3.12)', (tester) async {
          final server = MemoryLedgerServer();
          for (final account in [
            ...bookAccounts,
            account(
              'long',
              name: 'Tài khoản tiết kiệm Techcombank chi nhánh Hà Nội',
            ),
          ]) {
            seedAccount(server, account);
          }
          for (final category in bookCategories) {
            seedCategory(server, category);
          }
          const note =
              'Đi chợ cuối tuần mua rau, thịt, cá và trái cây cho cả nhà';
          final edited = (bookExpense as Expense).copyWith(
            note: note,
            amount: vnd(123456789000),
            account: owned('long'),
          );
          for (final transaction in [
            edited,
            bookIncome,
            (bookTransfer as Transfer).copyWith(to: owned('long')),
            bookFee,
          ]) {
            seedTransaction(server, transaction);
          }
          seedHistory(
            server,
            'h-edit',
            before: bookExpense,
            after: edited,
            by: 'uid-lan',
            at: localAt(bookToday, 20, 10),
          );
          seedHistory(
            server,
            'h-lost',
            before: bookExpense,
            after: edited.copyWith(note: 'Cũ'),
            by: 'test-uid',
            at: localAt(bookToday, 20, 8),
            rejectedVersion: true,
          );
          final issues = MemorySyncIssuesRepository(
            issues: SyncIssues(
              rejected: [
                refusedChange(
                  'w1',
                  reason: RejectReason.olderEdit,
                  transactions: [edited],
                  changeCount: 3,
                  announced: true,
                ),
                refusedChange(
                  'w2',
                  reason: RejectReason.clockSkew,
                  transactions: [bookIncome],
                  announced: true,
                ),
              ],
            ),
          );
          await pumpAuthApp(
            tester,
            ledger: MemoryLedgerBackend(server),
            auth: FakeAuthService.signedIn(),
            syncIssues: issues,
            location: '/book/transaction/tx-chi',
            locale: locale,
            size: layout.size,
            textScale: layout.textScale,
            longText: true,
          );
          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('edit-history')), findsOneWidget);
          for (final location in [
            '/book/transaction/tx-chi',
            '/book',
            '/home',
            '/sync-review',
          ]) {
            routerOf(tester).go(location);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: location);
            final scrollable = find.byType(Scrollable).first;
            for (var i = 0; i < 10; i++) {
              await tester.drag(scrollable, const Offset(0, -300));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull, reason: location);
            }
          }
        });

        for (final destination in AppDestination.values) {
          testWidgets('${destination.name} (${destination.path})', (
            tester,
          ) async {
            await pumpAt(tester, location: destination.path);
            final page = tester.widget<DestinationPage>(
              find.byType(DestinationPage),
            );
            expect(page.destination, destination);
            if (destination == AppDestination.settings) {
              expect(find.byType(SettingsScreen), findsOneWidget);
              // The long strings and the large text are really in place.
              final strings = lookupAppLocalizations(locale);
              expect(
                find.text(lengthened(strings.settingsLanguageHeading)),
                findsOneWidget,
              );
              expect(
                MediaQuery.textScalerOf(
                  tester.element(find.byType(SettingsScreen)),
                ).scale(1),
                layout.textScale,
              );
            }
          });
        }

        for (final tab in AppDestination.bottomTabs) {
          testWidgets('the bottom bar and the ⚙ button on ${tab.name} '
              '(Story 4.19)', (tester) async {
            await pumpAt(tester, location: tab.path);
            final hubButton = find.byKey(const ValueKey('hub-button'));
            final bar = find.byType(AppBottomNav);
            if (layout.size.width >= 840) {
              expect(bar, findsNothing);
              expect(hubButton, findsNothing);
              return;
            }
            expect(bar, findsOneWidget);
            final strings = lookupAppLocalizations(locale);
            for (final destination in AppDestination.bottomTabs) {
              expect(
                find.descendant(
                  of: bar,
                  matching: find.text(lengthened(destination.label(strings))),
                ),
                findsOneWidget,
                reason: destination.name,
              );
            }
            expect(hubButton, findsOneWidget);
            final rect = tester.getRect(hubButton);
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(layout.size.width));
          });
        }

        testWidgets('the hub has nine rows and no bottom bar '
            '(Story 4.19)', (tester) async {
          await pumpAt(tester, location: '/household');
          expect(find.byType(AppBottomNav), findsNothing);
          expect(find.byType(HubLinkRow), findsNWidgets(9));
        });
      });
    }
  }

  group('Home "Ghi nhanh" and its three tiles (Story 4.20)', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final width in [320.0, 360.0, 600.0, 840.0, 1000.0, 1600.0]) {
        for (final scale in [1.0, 1.3, 2.0]) {
          testWidgets(
            '$locale, ${width.toInt()} wide, ${(scale * 100).round()}% text: '
            'three equal tiles of one height in one row, inside the content',
            (tester) async {
              await pumpShell(
                tester,
                size: Size(width, 800),
                locale: locale,
                textScale: scale,
              );
              expect(tester.takeException(), isNull);
              final tiles = [
                for (final kind in ['expense', 'income', 'transfer'])
                  find.byKey(ValueKey('quick-record-$kind')),
              ];
              expect(tiles.first, findsOneWidget);
              final rects = [for (final tile in tiles) tester.getRect(tile)];
              for (final rect in rects) {
                expect(rect.left, greaterThanOrEqualTo(0));
                expect(rect.right, lessThanOrEqualTo(width));
                expect(rect.width, greaterThanOrEqualTo(48));
                expect(rect.height, greaterThanOrEqualTo(48));
              }
              // One row, equal widths, one height, in order.
              expect(rects[0].top, rects[1].top);
              expect(rects[1].top, rects[2].top);
              expect(rects[0].width, moreOrLessEquals(rects[1].width));
              expect(rects[1].width, moreOrLessEquals(rects[2].width));
              expect(rects[0].height, rects[1].height);
              expect(rects[1].height, rects[2].height);
              expect(rects[0].right, lessThan(rects[1].left));
              expect(rects[1].right, lessThan(rects[2].left));
            },
          );
        }
      }
    }
  });
  group('Lean rows, day blocks and totals strip (Story 4.13)', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final width in [320.0, 360.0, 600.0, 1000.0]) {
        for (final scale in [1.0, 1.3, 2.0]) {
          testWidgets(
            '$locale, ${width.toInt()} wide, ${(scale * 100).round()}% text: '
            'the book rows, the blocks and the strip hold; Home too',
            (tester) async {
              await pumpBook(
                tester,
                size: Size(width, 1000),
                locale: locale,
                textScale: scale,
              );
              expect(tester.takeException(), isNull);
              final strip = find.byType(SummaryStrip);
              expect(strip, findsOneWidget);
              expect(tester.getRect(strip).right, lessThanOrEqualTo(width));
              final blocks = find.byType(DayGroup);
              // The expanded window has the table, not the day blocks.
              if (width < expandedMinWidth) expect(blocks, findsWidgets);
              for (final block in blocks.evaluate()) {
                final rect = tester.getRect(
                  find.byElementPredicate((e) => e == block),
                );
                expect(rect.left, greaterThanOrEqualTo(0));
                expect(rect.right, lessThanOrEqualTo(width));
              }
              for (final row in find.byType(TransactionRow).evaluate()) {
                final rect = tester.getRect(
                  find.byElementPredicate((e) => e == row),
                );
                expect(rect.right, lessThanOrEqualTo(width));
                expect(
                  rect.height,
                  greaterThanOrEqualTo(TransactionRowTokens.minHeight),
                );
              }
            },
          );
          testWidgets(
            '$locale, ${width.toInt()} wide, ${(scale * 100).round()}% text: '
            'Home holds: the Period card, the block of recent rows',
            (tester) async {
              await pumpBook(
                tester,
                location: '/home',
                size: Size(width, 1000),
                locale: locale,
                textScale: scale,
              );
              expect(tester.takeException(), isNull);
              expect(find.byType(PeriodCard), findsOneWidget);
              expect(
                tester.getRect(find.byType(PeriodCard)).right,
                lessThanOrEqualTo(width),
              );
            },
          );
        }
      }
    }
  });

  group('Home order and two columns (Story 4.15)', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final width in [320.0, 360.0, 600.0, 900.0, 1280.0, 1600.0]) {
        for (final scale in [1.0, 1.3, 2.0]) {
          testWidgets(
            '$locale, ${width.toInt()} wide, ${(scale * 100).round()}% text: '
            'Home holds in one column or two, nothing cut or overflowing',
            (tester) async {
              await pumpBook(
                tester,
                location: '/home',
                size: Size(width, 900),
                locale: locale,
                textScale: scale,
              );
              expect(tester.takeException(), isNull);
              expect(find.byType(PeriodCard), findsOneWidget);
              final right = find.byKey(const ValueKey('home-right-column'));
              // Two columns only on an expanded window, from 960 of content.
              expect(
                right.evaluate().isNotEmpty,
                width >= expandedMinWidth &&
                    width - sidebarNavWidth >= homeTwoColumnsFromWidth,
              );
              if (right.evaluate().isNotEmpty) {
                expect(
                  tester.getSize(right).width,
                  greaterThanOrEqualTo(homeRightColumnMinWidth),
                );
              }
              for (final card in find.byType(PeriodCard).evaluate()) {
                final rect = tester.getRect(find.byWidget(card.widget));
                expect(rect.right, lessThanOrEqualTo(width));
              }
            },
          );
        }
      }
    }
  });

  group('Pinned book header (Story 4.14)', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final brightness in Brightness.values) {
        for (final width in [320.0, 360.0, 600.0, 1280.0]) {
          for (final scale in [1.0, 1.3, 2.0]) {
            testWidgets('$locale, ${brightness.name}, ${width.toInt()} wide, '
                '${(scale * 100).round()}% text: the range, 🔍 and "Bộ lọc" '
                'with its badge, the search row and the chips hold', (
              tester,
            ) async {
              await pumpBook(
                tester,
                size: Size(width, 800),
                locale: locale,
                textScale: scale,
                brightness: brightness,
              );
              expect(tester.takeException(), isNull);
              final compact = width < expandedMinWidth;
              if (compact) {
                await tester.tap(
                  find.byKey(const ValueKey('book-search-button')),
                );
                await tester.pumpAndSettle();
              }
              ProviderScope.containerOf(tester.element(find.byType(BookBody)))
                  .read(bookFilterProvider.notifier)
                ..setCategories({bookFoodId})
                ..setKinds({TransactionKind.expense, TransactionKind.income})
                ..setCreators({'uid-lan', 'test-uid'});
              await tester.pumpAndSettle();

              expect(tester.takeException(), isNull);
              final button = find.byKey(const ValueKey('book-filter-button'));
              expect(button, findsOneWidget);
              expect(tester.getRect(button).right, lessThanOrEqualTo(width));
              expect(
                find.byKey(const ValueKey('book-filter-badge')),
                compact ? findsOneWidget : findsNothing,
              );
              // Every chip is built; the row scrolls, nothing is cut.
              expect(find.byType(BookFilterChips), findsOneWidget);
              expect(
                tester.getRect(find.byType(BookToolbar)).right,
                lessThanOrEqualTo(width),
              );
            });
          }
        }
      }
    }
  });

  group('Reports and money accounts at 200% text (Story 19.5)', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final width in [320.0, 840.0]) {
        testWidgets(
          '$locale, ${width.toInt()} wide: S16 with its cards and grouped '
          'lists holds',
          (tester) async {
            await pumpBook(
              tester,
              location: '/reports',
              size: Size(width, 900),
              locale: locale,
              textScale: 2,
            );
            expect(tester.takeException(), isNull);
            final body = find.byKey(const ValueKey('reports-body'));
            for (var i = 0; i < 8; i++) {
              await tester.drag(body, const Offset(0, -300));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
          },
        );

        testWidgets(
          '$locale, ${width.toInt()} wide: S24 with the net worth hero and '
          'its groups holds',
          (tester) async {
            final server = MemoryLedgerServer();
            seedGroup(server, accountGroup('G', name: 'Ngân hàng Việt Nam'));
            seedAccount(
              server,
              account(
                'T',
                name: 'Techcombank chi nhánh Hà Nội',
                groupId: 'G',
                initialBalance: vnd(-1234567890),
              ),
            );
            seedTransaction(
              server,
              income(
                'old',
                amount: vnd(1000),
                account: owned('T'),
                occurredOn: CalendarDay(2026, 9, 10),
              ),
            );
            await pumpShell(
              tester,
              location: '/accounts',
              size: Size(width, 900),
              locale: locale,
              textScale: 2,
              ledger: MemoryLedgerBackend(server),
            );
            expect(tester.takeException(), isNull);
            await tester.tap(find.byKey(const ValueKey('net-worth-row')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const ValueKey('net-worth-lines')),
              findsOneWidget,
            );
          },
        );
      }
    }
  });

  group('Ăn uống: S70, the consent screen and the frame (Story 21.3)', () {
    Future<void> pumpMeals(
      WidgetTester tester, {
      required String location,
      required Size size,
      required Locale locale,
      required double textScale,
      bool enabled = false,
    }) async {
      final backend = MemoryNutritionBackend(MemoryNutritionServer());
      await pumpShell(
        tester,
        location: location,
        size: size,
        locale: locale,
        textScale: textScale,
        overrides: [
          nutritionBackendProvider.overrideWithValue(backend),
          ledgerScopeProvider.overrideWithValue(
            const LedgerScope(
              householdId: testHouseholdId,
              uid: 'u1',
              membershipId: 'm1',
            ),
          ),
          consentStateProvider.overrideWith(
            (ref) => Stream.value(acceptedConsent()),
          ),
        ],
      );
      backend.setSettings(
        NutritionSettings(
          editedAt: DateTime.utc(2026, 12, 14),
          enabled: enabled,
          consentId: enabled ? 'c1' : null,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    for (final locale in AppLocalizations.supportedLocales) {
      for (final (size, textScale) in [
        (const Size(320, 640), 2.0),
        (const Size(360, 800), 2.0),
        (const Size(673, 841), 1.0),
        (const Size(1280, 800), 1.0),
      ]) {
        testWidgets(
          '$locale, ${size.width.toInt()} wide, ${(textScale * 100).toInt()}% '
          'text: nothing overflows',
          (tester) async {
            for (final (location, enabled) in [
              ('/household/meals', false),
              (AppRoutes.mealsConsent, false),
              ('/household/meals', true),
            ]) {
              await pumpMeals(
                tester,
                location: location,
                size: size,
                locale: locale,
                textScale: textScale,
                enabled: enabled,
              );
            }
          },
        );
      }
    }
  });
}
