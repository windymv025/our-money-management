import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/household/member_detail_screen.dart';
import 'package:our_money/presentation/household/members_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/fake_connectivity_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/offline_command_repositories.dart';
import '../../support/shell_harness.dart';

/// Operating systems with their own goldens: run `flutter test
/// --update-goldens` on both (Linux in WSL on Windows) after an intended UI
/// change.
const Set<String> _goldenPlatforms = {'linux', 'windows'};

const String _lanPath = '/household/members/uid-lan';

/// Members whose answer never comes.
class _SilentMembers extends FakeMembersRepository {
  final StreamController<List<HouseholdMember>> _never = StreamController();

  @override
  Stream<List<HouseholdMember>> watchMembers(String householdId) =>
      _never.stream;
}

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Future<void> pumpDetail(
    WidgetTester tester, {
    String location = _lanPath,
    FakeMembersRepository? members,
    FakeHouseholdRepository? households,
    Size size = compactSize,
    Locale locale = fallbackLocale,
    double textScale = 1,
    bool settle = true,
  }) => pumpShell(
    tester,
    location: location,
    members: members,
    households: households,
    size: size,
    locale: locale,
    textScale: textScale,
    settle: settle,
  );

  Finder inDialog(Finder finder) =>
      find.descendant(of: find.byType(ConfirmDialog), matching: finder);

  Finder snackBarText(String text) =>
      find.descendant(of: find.byType(SnackBar), matching: find.text(text));

  /// The role row titled [label] on S22.
  Finder roleRow(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(TwoLineRow));

  /// Where to tap the role row titled [label]: its title.
  Finder roleTitle(String label) =>
      find.descendant(of: roleRow(label), matching: find.text(label));

  /// Whether the role row titled [label] shows the check.
  bool isChecked(String label) => find
      .descendant(
        of: roleRow(label),
        matching: find.byIcon(Symbols.check_rounded),
      )
      .evaluate()
      .isNotEmpty;

  /// Taps the role row [label] and confirms the dialog with [action].
  Future<void> chooseRole(
    WidgetTester tester,
    String label, {
    required String action,
  }) async {
    await tester.tap(roleTitle(label));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmDialog), findsOneWidget);
    await tester.tap(inDialog(find.text(action)));
  }

  group('the owner on S22 of an editor', () {
    testWidgets('shows the name, the role, the two roles and the transfer', (
      tester,
    ) async {
      await pumpDetail(tester);

      expect(find.byType(MemberDetailBody), findsOneWidget);
      expect(find.text('Lan'), findsOneWidget);
      expect(find.text(vi.memberDetailRoleHeading), findsOneWidget);
      expect(find.text(vi.inviteRoleEditorDescription), findsOneWidget);
      expect(find.text(vi.inviteRoleViewerDescription), findsOneWidget);
      expect(isChecked(vi.roleEditor), isTrue);
      expect(isChecked(vi.roleViewer), isFalse);
      expect(find.text(vi.transferOwnershipAction), findsOneWidget);
    });

    testWidgets('screen readers hear the current role as selected', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpDetail(tester);

      expect(
        tester.getSemantics(roleRow(vi.roleEditor)),
        matchesSemantics(
          label: '${vi.roleEditor}\n${vi.inviteRoleEditorDescription}',
          isSelected: true,
          hasSelectedState: true,
          isInMutuallyExclusiveGroup: true,
        ),
      );
      expect(
        tester.getSemantics(roleRow(vi.roleViewer)),
        matchesSemantics(
          label: '${vi.roleViewer}\n${vi.inviteRoleViewerDescription}',
          isButton: true,
          hasSelectedState: true,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('Người xem asks first, then changes the role: the check moves '
        'and "Đã đổi Vai trò thành Người xem"', (tester) async {
      final members = FakeMembersRepository();
      await pumpDetail(tester, members: members);

      await tester.tap(roleTitle(vi.roleViewer));
      await tester.pumpAndSettle();
      expect(
        inDialog(find.text(vi.changeRoleTitle(vi.roleViewer))),
        findsOneWidget,
      );
      expect(
        inDialog(find.text(vi.changeRoleToViewerBody('Lan'))),
        findsOneWidget,
      );
      expect(members.roleChanges, isEmpty);
      await tester.tap(inDialog(find.text(vi.changeRoleAction)));
      await tester.pumpAndSettle();

      expect(members.roleChanges, [
        (
          householdId: testHouseholdId,
          memberUid: 'uid-lan',
          role: HouseholdRole.viewer,
        ),
      ]);
      expect(snackBarText(vi.roleChanged(vi.roleViewer)), findsOneWidget);
      expect(isChecked(vi.roleViewer), isTrue);
      expect(isChecked(vi.roleEditor), isFalse);
    });

    testWidgets('the current role does nothing', (tester) async {
      final members = FakeMembersRepository();
      await pumpDetail(tester, members: members);

      await tester.tap(roleTitle(vi.roleEditor));
      await tester.pumpAndSettle();

      expect(find.byType(ConfirmDialog), findsNothing);
      expect(members.roleChanges, isEmpty);
    });

    testWidgets('"Huỷ" sends nothing', (tester) async {
      final members = FakeMembersRepository();
      await pumpDetail(tester, members: members);

      await tester.tap(roleTitle(vi.roleViewer));
      await tester.pumpAndSettle();
      await tester.tap(inDialog(find.text(vi.commonCancel)));
      await tester.pumpAndSettle();

      expect(find.byType(ConfirmDialog), findsNothing);
      expect(members.roleChanges, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
      expect(isChecked(vi.roleEditor), isTrue);
    });

    testWidgets('a viewer made an editor gets the editor body', (tester) async {
      final members = FakeMembersRepository();
      await pumpDetail(
        tester,
        members: members,
        location: '/household/members/uid-viewer',
      );

      await tester.tap(roleTitle(vi.roleEditor));
      await tester.pumpAndSettle();
      expect(
        inDialog(find.text(vi.changeRoleToEditorBody(vi.membersUnnamed))),
        findsOneWidget,
      );
      await tester.tap(inDialog(find.text(vi.changeRoleAction)));
      await tester.pumpAndSettle();
      expect(members.roleChanges.single.role, HouseholdRole.editor);
      expect(snackBarText(vi.roleChanged(vi.roleEditor)), findsOneWidget);
    });

    testWidgets('offline: "Cần mạng để đổi Vai trò", and "Thử lại" sends the '
        'same change again', (tester) async {
      final members = FakeMembersRepository()
        ..changeRoleResult = const Err(NetworkRequiredFailure());
      await pumpDetail(tester, members: members);

      await chooseRole(tester, vi.roleViewer, action: vi.changeRoleAction);
      await tester.pumpAndSettle();
      expect(snackBarText(vi.changeRoleNetworkRequired), findsOneWidget);
      expect(isChecked(vi.roleEditor), isTrue);

      members.changeRoleResult = const Ok(null);
      await tester.tap(find.text(vi.authTryAgain));
      await tester.pumpAndSettle();

      expect(members.roleChanges, hasLength(2));
      expect(members.roleChanges.last.role, HouseholdRole.viewer);
      expect(find.byType(ConfirmDialog), findsNothing);
      expect(snackBarText(vi.roleChanged(vi.roleViewer)), findsOneWidget);
      expect(isChecked(vi.roleViewer), isTrue);
    });

    testWidgets('another failure shows its message, without "Thử lại"', (
      tester,
    ) async {
      final members = FakeMembersRepository()
        ..changeRoleResult = const Err(ConflictFailure());
      await pumpDetail(tester, members: members);

      await chooseRole(tester, vi.roleViewer, action: vi.changeRoleAction);
      await tester.pumpAndSettle();

      expect(snackBarText(vi.failureConflict), findsOneWidget);
      expect(find.text(vi.authTryAgain), findsNothing);
      expect(isChecked(vi.roleEditor), isTrue);
    });

    testWidgets('while it is on its way: every button off, a progress ring', (
      tester,
    ) async {
      final hold = Completer<void>();
      final members = FakeMembersRepository()..hold = hold;
      await pumpDetail(tester, members: members);

      await chooseRole(tester, vi.roleViewer, action: vi.changeRoleAction);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final transfer = tester.widget<TonalButton>(
        find.ancestor(
          of: find.text(vi.transferOwnershipAction),
          matching: find.byType(TonalButton),
        ),
      );
      expect(transfer.onPressed, isNull);
      await tester.tap(roleTitle(vi.roleViewer), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ConfirmDialog), findsNothing);
      expect(members.roleChanges, hasLength(1));

      hold.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(snackBarText(vi.roleChanged(vi.roleViewer)), findsOneWidget);
    });

    testWidgets('"Chuyển quyền Chủ hộ" asks first, then hands over: no '
        'snackbar of its own; the actions go once the role changes', (
      tester,
    ) async {
      final households = FakeHouseholdRepository.owner();
      final members = FakeMembersRepository();
      await pumpDetail(tester, members: members, households: households);

      await tester.tap(find.text(vi.transferOwnershipAction));
      await tester.pumpAndSettle();
      expect(
        inDialog(find.text(vi.transferOwnershipTitle('Lan'))),
        findsOneWidget,
      );
      expect(
        inDialog(find.text(vi.transferOwnershipBody('Lan', vi.roleEditor))),
        findsOneWidget,
      );
      await tester.tap(inDialog(find.text(vi.transferOwnershipConfirm)));
      // The server answers; the user's new role arrives right after.
      households.emit([testHousehold(role: HouseholdRole.editor)]);
      await tester.pumpAndSettle();

      expect(members.transfers, [
        (householdId: testHouseholdId, memberUid: 'uid-lan'),
      ]);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text(vi.memberDetailRoleHeading), findsNothing);
      expect(find.text(vi.transferOwnershipAction), findsNothing);
      // Lan is the owner now.
      expect(find.text(vi.roleOwner), findsOneWidget);
    });

    testWidgets('transfer offline: "Cần mạng để chuyển quyền Chủ hộ", and '
        '"Thử lại" hands over', (tester) async {
      final members = FakeMembersRepository()
        ..transferResult = const Err(NetworkRequiredFailure());
      await pumpDetail(tester, members: members);

      await tester.tap(find.text(vi.transferOwnershipAction));
      await tester.pumpAndSettle();
      await tester.tap(inDialog(find.text(vi.transferOwnershipConfirm)));
      await tester.pumpAndSettle();
      expect(snackBarText(vi.transferOwnershipNetworkRequired), findsOneWidget);

      members.transferResult = const Ok(null);
      await tester.tap(find.text(vi.authTryAgain));
      await tester.pumpAndSettle();
      expect(members.transfers, hasLength(2));
      expect(find.text(vi.transferOwnershipAction), findsNothing);
    });

    testWidgets('transfer refused: the failure message', (tester) async {
      final members = FakeMembersRepository()
        ..transferResult = const Err(PermissionDeniedFailure());
      await pumpDetail(tester, members: members);

      await tester.tap(find.text(vi.transferOwnershipAction));
      await tester.pumpAndSettle();
      await tester.tap(inDialog(find.text(vi.transferOwnershipConfirm)));
      await tester.pumpAndSettle();

      expect(snackBarText(vi.failurePermissionDenied), findsOneWidget);
      expect(find.text(vi.transferOwnershipAction), findsOneWidget);
    });

    testWidgets('losing the owner role: the actions go at once and an open '
        'dialog closes', (tester) async {
      final households = FakeHouseholdRepository.owner();
      final members = FakeMembersRepository();
      await pumpDetail(tester, members: members, households: households);
      await tester.tap(roleTitle(vi.roleViewer));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmDialog), findsOneWidget);

      households.emit([testHousehold(role: HouseholdRole.editor)]);
      await tester.pumpAndSettle();

      expect(find.byType(ConfirmDialog), findsNothing);
      expect(find.text(vi.memberDetailRoleHeading), findsNothing);
      expect(find.text(vi.transferOwnershipAction), findsNothing);
      expect(find.text('Lan'), findsOneWidget);
      expect(members.roleChanges, isEmpty);
    });

    testWidgets('back returns to S21', (tester) async {
      final router = await pumpShell(tester, location: _lanPath);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/household/members');
      expect(find.byType(MembersScreenBody), findsOneWidget);
    });
  });

  group('removing a member', () {
    Future<void> openRemove(WidgetTester tester) async {
      final remove = find.text(vi.memberRemoveAction);
      await tester.ensureVisible(remove);
      await tester.pumpAndSettle();
      await tester.tap(remove);
      await tester.pumpAndSettle();
    }

    testWidgets('"Xoá khỏi Hộ" is a danger tonal button under the '
        'transfer', (tester) async {
      await pumpDetail(tester);

      final button = find.ancestor(
        of: find.text(vi.memberRemoveAction),
        matching: find.byType(DangerTonalButton),
      );
      expect(button, findsOneWidget);
      final text = tester.widget<Text>(find.text(vi.memberRemoveAction));
      final style = DefaultTextStyle.of(
        tester.element(find.text(vi.memberRemoveAction)),
      ).style;
      final onDanger = tester
          .element(find.text(vi.memberRemoveAction))
          .appColors
          .onDangerTonal;
      expect(text.style?.color ?? style.color, onDanger);
      expect(
        tester.getTopLeft(find.text(vi.memberRemoveAction)).dy,
        greaterThan(
          tester.getTopLeft(find.text(vi.transferOwnershipAction)).dy,
        ),
      );
    });

    testWidgets('asks first with what it means, then removes: back to S21 '
        'with "Đã xoá Lan khỏi Hộ", Lan gone from the list', (tester) async {
      final members = FakeMembersRepository();
      final router = await pumpShell(
        tester,
        location: _lanPath,
        members: members,
      );

      await openRemove(tester);
      expect(inDialog(find.text(vi.memberRemoveTitle('Lan'))), findsOneWidget);
      expect(inDialog(find.text(vi.memberRemoveBody('Lan'))), findsOneWidget);
      expect(members.removals, isEmpty);
      await tester.tap(inDialog(find.text(vi.memberRemoveAction)));
      await tester.pumpAndSettle();

      expect(members.removals, [
        (householdId: testHouseholdId, memberUid: 'uid-lan'),
      ]);
      expect(currentPath(router), '/household/members');
      expect(find.byType(MembersScreenBody), findsOneWidget);
      expect(snackBarText(vi.memberRemoved('Lan')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(MembersScreenBody),
          matching: find.text('Lan'),
        ),
        findsNothing,
      );
    });

    testWidgets('"Huỷ" removes nobody', (tester) async {
      final members = FakeMembersRepository();
      await pumpDetail(tester, members: members);

      await openRemove(tester);
      await tester.tap(inDialog(find.text(vi.commonCancel)));
      await tester.pumpAndSettle();

      expect(find.byType(ConfirmDialog), findsNothing);
      expect(members.removals, isEmpty);
      expect(find.text(vi.memberRemoveAction), findsOneWidget);
    });

    testWidgets(
      'offline: "Cần mạng để xoá Thành viên", and "Thử lại" removes',
      (tester) async {
        final members = FakeMembersRepository()
          ..removeResult = const Err(NetworkRequiredFailure());
        final router = await pumpShell(
          tester,
          location: _lanPath,
          members: members,
        );

        await openRemove(tester);
        await tester.tap(inDialog(find.text(vi.memberRemoveAction)));
        await tester.pumpAndSettle();
        expect(snackBarText(vi.memberRemoveNetworkRequired), findsOneWidget);
        expect(currentPath(router), _lanPath);

        members.removeResult = const Ok(null);
        await tester.tap(find.text(vi.authTryAgain));
        await tester.pumpAndSettle();

        expect(members.removals, hasLength(2));
        expect(currentPath(router), '/household/members');
        expect(snackBarText(vi.memberRemoved('Lan')), findsOneWidget);
      },
    );

    testWidgets('another failure shows its message, without "Thử lại"', (
      tester,
    ) async {
      final members = FakeMembersRepository()
        ..removeResult = const Err(NotFoundFailure());
      await pumpDetail(tester, members: members);

      await openRemove(tester);
      await tester.tap(inDialog(find.text(vi.memberRemoveAction)));
      await tester.pumpAndSettle();

      expect(snackBarText(vi.failureNotFound), findsOneWidget);
      expect(find.text(vi.authTryAgain), findsNothing);
      expect(find.text(vi.memberRemoveAction), findsOneWidget);
    });

    testWidgets('while it is on its way: every button off, a progress ring', (
      tester,
    ) async {
      final hold = Completer<void>();
      final members = FakeMembersRepository()..hold = hold;
      await pumpDetail(tester, members: members);

      await openRemove(tester);
      await tester.tap(inDialog(find.text(vi.memberRemoveAction)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      for (final label in [vi.memberRemoveAction, vi.transferOwnershipAction]) {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (w) => w is TonalButton || w is DangerTonalButton,
          ),
        );
        final onPressed = switch (tester.widget(button)) {
          TonalButton(:final onPressed) => onPressed,
          DangerTonalButton(:final onPressed) => onPressed,
          _ => fail('not a tonal button'),
        };
        expect(onPressed, isNull);
      }

      hold.complete();
      await tester.pumpAndSettle();
      expect(members.removals, hasLength(1));
      expect(snackBarText(vi.memberRemoved('Lan')), findsOneWidget);
    });
  });

  group('no actions', () {
    for (final (name, household) in [
      ('an editor', testHousehold(role: HouseholdRole.editor)),
      ('a viewer', testHousehold(role: HouseholdRole.viewer)),
    ]) {
      testWidgets('$name sees the member only', (tester) async {
        await pumpDetail(
          tester,
          households: FakeHouseholdRepository.owner(household),
        );
        expect(find.text('Lan'), findsOneWidget);
        expect(find.text(vi.roleEditor), findsOneWidget);
        expect(find.text(vi.memberDetailRoleHeading), findsNothing);
        expect(find.text(vi.transferOwnershipAction), findsNothing);
        expect(find.text(vi.memberRemoveAction), findsNothing);
      });
    }

    testWidgets('the owner on their own S22', (tester) async {
      await pumpDetail(tester, location: '/household/members/test-uid');
      expect(find.text('Minh (Bạn)'), findsOneWidget);
      expect(find.text(vi.memberDetailRoleHeading), findsNothing);
      expect(find.text(vi.transferOwnershipAction), findsNothing);
      expect(find.text(vi.memberRemoveAction), findsNothing);
    });

    testWidgets('the owner on the S22 of another owner', (tester) async {
      await pumpDetail(
        tester,
        members: FakeMembersRepository(
          members: [
            ...testMembers,
            const HouseholdMember(
              uid: 'uid-owner-2',
              displayName: 'Mai',
              role: HouseholdRole.owner,
              status: MemberStatus.active,
            ),
          ],
        ),
        location: '/household/members/uid-owner-2',
      );
      expect(find.text('Mai'), findsOneWidget);
      expect(find.text(vi.transferOwnershipAction), findsNothing);
      expect(find.text(vi.memberRemoveAction), findsNothing);
    });

    for (final uid in ['uid-left', 'uid-nobody']) {
      testWidgets('$uid: "Thành viên này không còn trong Hộ"', (tester) async {
        await pumpDetail(tester, location: '/household/members/$uid');
        expect(find.text(vi.memberDetailGone), findsOneWidget);
        expect(find.text('Hùng'), findsNothing);
        expect(find.text(vi.transferOwnershipAction), findsNothing);
        expect(find.text(vi.memberRemoveAction), findsNothing);
      });
    }

    testWidgets('the household loads: a progress ring, not "gone"', (
      tester,
    ) async {
      final pending = StreamController<CurrentHousehold?>();
      addTearDown(pending.close);
      await pumpDetail(
        tester,
        households: FakeHouseholdRepository.owner()
          ..householdAnswer = () => pending.stream,
        settle: false,
      );
      expect(find.byType(MembersProgress), findsOneWidget);
      expect(find.text(vi.memberDetailGone), findsNothing);
      expect(find.text(vi.memberDetailRoleHeading), findsNothing);
      expect(find.text(vi.transferOwnershipAction), findsNothing);
      expect(find.text(vi.memberRemoveAction), findsNothing);
    });

    testWidgets('the members load: a progress ring', (tester) async {
      await pumpDetail(tester, members: _SilentMembers(), settle: false);
      expect(find.byType(MembersProgress), findsOneWidget);
      expect(find.text(vi.memberDetailGone), findsNothing);
    });

    testWidgets('the members cannot be read: membersLoadFailed', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        members: FakeMembersRepository()..membersError = StateError('down'),
      );
      expect(find.text(vi.membersLoadFailed), findsOneWidget);
      expect(find.text(vi.transferOwnershipAction), findsNothing);
      expect(find.text(vi.memberRemoveAction), findsNothing);
    });
  });

  group('layout', () {
    testWidgets('compact: back button and "Chi tiết Thành viên" in the top '
        'bar', (tester) async {
      await pumpDetail(tester);
      expect(find.byType(BackButton), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppTopBar),
          matching: find.text(vi.memberDetailTitle),
        ),
        findsOneWidget,
      );
    });

    testWidgets('expanded: the title as page heading, no back button, '
        '"Hộ và Cài đặt" selected', (tester) async {
      await pumpDetail(tester, size: expandedSize);
      expect(find.byType(AppSidebarNav), findsOneWidget);
      expect(find.byType(AppTopBar), findsNothing);
      expect(find.byType(BackButton), findsNothing);
      expect(find.text(vi.memberDetailTitle), findsOneWidget);
      expect(
        tester.widget<AppSidebarNav>(find.byType(AppSidebarNav)).selected,
        AppDestination.householdHub,
      );
      expect(find.text(vi.transferOwnershipAction), findsOneWidget);
    });

    testWidgets('in English', (tester) async {
      await pumpDetail(tester, locale: const Locale('en'));
      expect(find.text(en.memberDetailTitle), findsOneWidget);
      expect(find.text(en.memberDetailRoleHeading), findsOneWidget);
      expect(find.text(en.transferOwnershipAction), findsOneWidget);
      await tester.tap(roleTitle(en.roleViewer));
      await tester.pumpAndSettle();
      expect(
        inDialog(find.text(en.changeRoleTitle(en.roleViewer))),
        findsOneWidget,
      );
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('200% text at 360 in $locale: no overflow, dialogs '
          'included', (tester) async {
        final l10n = locale.languageCode == 'en' ? en : vi;
        await pumpDetail(tester, locale: locale, textScale: 2);
        expect(tester.takeException(), isNull);

        final transfer = find.text(l10n.transferOwnershipAction);
        await tester.ensureVisible(transfer);
        await tester.pumpAndSettle();
        await tester.tap(transfer);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final confirm = inDialog(find.text(l10n.transferOwnershipConfirm));
        expect(confirm.hitTestable(), findsOneWidget);
        await tester.tap(inDialog(find.text(l10n.commonCancel)));
        await tester.pumpAndSettle();

        final viewer = roleTitle(l10n.roleViewer);
        await tester.ensureVisible(viewer);
        await tester.pumpAndSettle();
        await tester.tap(viewer);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          inDialog(find.text(l10n.changeRoleAction)).hitTestable(),
          findsOneWidget,
        );
      });
    }
  });

  testWidgets('S22 compact light golden: the owner on an editor', (
    tester,
  ) async {
    await pumpDetail(tester);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/member_detail_owner_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('offline through the Firestore adapter (Story 2.8): "Cần mạng '
      'để đổi Vai trò" with "Thử lại" at once, and no Command is called', (
    tester,
  ) async {
    final connectivity = FakeConnectivityService.offline();
    final members = OfflineCommandsMembersRepository(
      FakeMembersRepository(),
      connectivity: connectivity,
    );
    await pumpShell(
      tester,
      location: _lanPath,
      members: members,
      connectivity: connectivity,
    );

    await chooseRole(tester, vi.roleViewer, action: vi.changeRoleAction);
    await tester.pumpAndSettle();
    expect(snackBarText(vi.changeRoleNetworkRequired), findsOneWidget);
    expect(find.text(vi.authTryAgain), findsOneWidget);
    expect(isChecked(vi.roleEditor), isTrue);

    await tester.tap(find.text(vi.authTryAgain));
    await tester.pumpAndSettle();
    expect(snackBarText(vi.changeRoleNetworkRequired), findsOneWidget);
    expect(connectivity.checks, 2);
    expect(members.functions.names, isEmpty);
    expect(members.reporter.recorded, isEmpty);
  });
}
