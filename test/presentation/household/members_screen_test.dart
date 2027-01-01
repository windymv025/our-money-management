import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart' show ledgerStateProvider;
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/household/member_detail_screen.dart';
import 'package:our_money/presentation/household/members_screen.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/services/connectivity_service.dart';

import '../../support/book_harness.dart' show TestLedger;
import '../../support/fake_auth_service.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_local_data_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/offline_command_repositories.dart';
import '../../support/shell_harness.dart';
import '../../support/sync_issues_fixtures.dart';

/// Operating systems with their own goldens: run `flutter test
/// --update-goldens` on both (Linux in WSL on Windows) after an intended UI
/// change.
const Set<String> _goldenPlatforms = {'linux', 'windows'};

const String _membersPath = '/household/members';

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Future<void> pumpMembers(
    WidgetTester tester, {
    FakeMembersRepository? members,
    FakeHouseholdRepository? households,
    FakeTextSharer? sharer,
    bool withInviteOrigin = true,
    Size size = compactSize,
    Locale locale = fallbackLocale,
    double textScale = 1,
  }) async {
    await pumpShell(
      tester,
      location: _membersPath,
      members: members,
      households: households,
      sharer: sharer?.call,
      withInviteOrigin: withInviteOrigin,
      size: size,
      locale: locale,
      textScale: textScale,
    );
  }

  /// Opens the invite sheet and picks [role].
  Future<void> createInvite(
    WidgetTester tester,
    AppLocalizations l10n, {
    HouseholdRole role = HouseholdRole.editor,
  }) async {
    await tester.tap(find.text(l10n.inviteCreateAction));
    await tester.pumpAndSettle();
    expect(find.byType(InviteSheet), findsOneWidget);
    expect(find.text(l10n.inviteRoleTitle), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(InviteSheet),
        matching: find.text(
          role == HouseholdRole.editor ? l10n.roleEditor : l10n.roleViewer,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inSheet(Finder finder) =>
      find.descendant(of: find.byType(InviteSheet), matching: finder);

  group('members', () {
    testWidgets('lists active members: owner first, "(Bạn)", unnamed', (
      tester,
    ) async {
      await pumpMembers(tester);

      expect(find.text(vi.membersHeading), findsOneWidget);
      final you = find.text('Minh (Bạn)');
      final lan = find.text('Lan');
      final unnamed = find.text(vi.membersUnnamed);
      expect(you, findsOneWidget);
      expect(lan, findsOneWidget);
      expect(unnamed, findsOneWidget);
      // A member who left is not listed.
      expect(find.text('Hùng'), findsNothing);
      expect(tester.getTopLeft(you).dy, lessThan(tester.getTopLeft(lan).dy));
      expect(
        tester.getTopLeft(lan).dy,
        lessThan(tester.getTopLeft(unnamed).dy),
      );
      expect(find.text(vi.roleOwner), findsWidgets);
      expect(find.text(vi.roleEditor), findsWidgets);
      expect(find.text(vi.roleViewer), findsWidgets);
    });

    testWidgets('says so when the members cannot be read', (tester) async {
      final members = FakeMembersRepository()
        ..membersError = StateError('down');
      await pumpMembers(tester, members: members);
      expect(find.text(vi.membersLoadFailed), findsOneWidget);
      expect(find.text('Lan'), findsNothing);
    });

    testWidgets('in English', (tester) async {
      await pumpMembers(tester, locale: const Locale('en'));
      expect(find.text('Minh (You)'), findsOneWidget);
      expect(find.text(en.membersUnnamed), findsOneWidget);
      expect(find.text(en.inviteCreateAction), findsOneWidget);
      expect(find.text(en.pendingInvitesHeading), findsOneWidget);
    });
  });

  group('S22 from the member rows (Story 2.6)', () {
    Finder memberRow(String name) =>
        find.ancestor(of: find.text(name), matching: find.byType(TwoLineRow));

    Finder chevronOf(String name) => find.descendant(
      of: memberRow(name),
      matching: find.byIcon(Symbols.chevron_right_rounded),
    );

    testWidgets('the owner taps another member: S22 of that member', (
      tester,
    ) async {
      final router = await pumpShell(tester, location: _membersPath);
      expect(chevronOf('Lan'), findsOneWidget);
      expect(chevronOf(vi.membersUnnamed), findsOneWidget);

      await tester.tap(find.text('Lan'));
      await tester.pumpAndSettle();

      expect(currentPath(router), '/household/members/uid-lan');
      expect(find.byType(MemberDetailBody), findsOneWidget);
      expect(find.text(vi.memberDetailTitle), findsOneWidget);
      expect(find.text(vi.transferOwnershipAction), findsOneWidget);
    });

    testWidgets('the row of another member is a button for screen readers', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpMembers(tester);
      expect(
        tester.getSemantics(memberRow('Lan')),
        matchesSemantics(
          label: 'Lan\n${vi.roleEditor}',
          isButton: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.text('Minh (Bạn)')),
        matchesSemantics(label: 'Minh (Bạn)\n${vi.roleOwner}'),
      );
      semantics.dispose();
    });

    testWidgets("the owner's own row opens nothing", (tester) async {
      final router = await pumpShell(tester, location: _membersPath);
      expect(chevronOf('Minh (Bạn)'), findsNothing);

      await tester.tap(find.text('Minh (Bạn)'));
      await tester.pumpAndSettle();

      expect(currentPath(router), _membersPath);
      expect(find.byType(MemberDetailBody), findsNothing);
    });

    for (final (name, household) in [
      ('an editor', testHousehold(role: HouseholdRole.editor)),
      ('a viewer', testHousehold(role: HouseholdRole.viewer)),
    ]) {
      testWidgets('$name: no row opens anything', (tester) async {
        final router = await pumpShell(
          tester,
          location: _membersPath,
          households: FakeHouseholdRepository.owner(household),
        );
        expect(find.byIcon(Symbols.chevron_right_rounded), findsNothing);

        await tester.tap(find.text('Lan'));
        await tester.pumpAndSettle();

        expect(currentPath(router), _membersPath);
        expect(find.byType(MemberDetailBody), findsNothing);
      });
    }
  });

  group('by role', () {
    testWidgets('the owner sees "Tạo Lời mời" and the pending invites', (
      tester,
    ) async {
      final members = FakeMembersRepository();
      await pumpMembers(tester, members: members);

      // The button is on the top bar; with no pending invite the empty
      // state has one too, and the content has no other.
      expect(find.byKey(const ValueKey('members-invite')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppTopBar),
          matching: find.byKey(const ValueKey('members-invite')),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('invites-empty-create')),
        findsOneWidget,
      );
      expect(find.text(vi.inviteCreateAction), findsOneWidget);
      expect(find.text(vi.pendingInvitesHeading), findsOneWidget);
      expect(find.text(vi.pendingInvitesEmpty), findsOneWidget);
      expect(members.inviteListens, [testHouseholdId]);
    });

    for (final (name, household) in [
      ('an editor', testHousehold(role: HouseholdRole.editor)),
      ('a viewer', testHousehold(role: HouseholdRole.viewer)),
      (
        'a locked editor',
        testHousehold(role: HouseholdRole.editor, writeLocked: true),
      ),
    ]) {
      testWidgets('$name sees the members only, and no invite is read', (
        tester,
      ) async {
        final members = FakeMembersRepository(invites: [testInvite()]);
        await pumpMembers(
          tester,
          members: members,
          households: FakeHouseholdRepository.owner(household),
        );

        expect(find.text('Lan'), findsOneWidget);
        expect(find.text(vi.inviteCreateAction), findsNothing);
        expect(find.byKey(const ValueKey('members-invite')), findsNothing);
        expect(
          find.byKey(const ValueKey('invites-empty-create')),
          findsNothing,
        );
        expect(find.text(vi.pendingInvitesHeading), findsNothing);
        expect(find.text(vi.inviteRevokeAction), findsNothing);
        expect(members.inviteListens, isEmpty);
      });
    }

    testWidgets('owner to viewer while open: the invite parts go at once', (
      tester,
    ) async {
      final households = FakeHouseholdRepository.owner();
      final members = FakeMembersRepository(invites: [testInvite()]);
      await pumpMembers(tester, members: members, households: households);
      expect(find.text(vi.inviteRevokeAction), findsOneWidget);
      expect(members.activeInviteListeners, 1);

      households.emit([testHousehold(role: HouseholdRole.viewer)]);
      await tester.pumpAndSettle();

      expect(find.text(vi.inviteCreateAction), findsNothing);
      expect(find.text(vi.pendingInvitesHeading), findsNothing);
      expect(find.text(vi.inviteRevokeAction), findsNothing);
      expect(find.text('Lan'), findsOneWidget);
      expect(members.activeInviteListeners, 0);
    });

    testWidgets('losing the owner role closes an open invite sheet', (
      tester,
    ) async {
      final households = FakeHouseholdRepository.owner();
      await pumpMembers(tester, households: households);
      await tester.tap(find.text(vi.inviteCreateAction));
      await tester.pumpAndSettle();
      expect(find.byType(InviteSheet), findsOneWidget);

      households.emit([testHousehold(role: HouseholdRole.editor)]);
      await tester.pumpAndSettle();

      expect(find.byType(InviteSheet), findsNothing);
    });
  });

  group('create an invite', () {
    testWidgets('online: link and code show, the share sheet opens once', (
      tester,
    ) async {
      final members = FakeMembersRepository();
      final sharer = FakeTextSharer();
      await pumpMembers(tester, members: members, sharer: sharer);

      await tester.tap(find.text(vi.inviteCreateAction));
      await tester.pumpAndSettle();
      expect(find.text(vi.inviteRoleEditorDescription), findsOneWidget);
      expect(find.text(vi.inviteRoleViewerDescription), findsOneWidget);
      await tester.tap(inSheet(find.text(vi.roleEditor)));
      await tester.pumpAndSettle();

      final invite = members.created.single;
      expect(invite.role, HouseholdRole.editor);
      expect(invite.householdId, testHouseholdId);
      expect(invite.createdBy, 'test-uid');
      expect(invite.code, matches(RegExp(r'^[0-9A-HJKMNP-TV-Z]{28}$')));

      final link = 'https://ourmoney.test/join/${invite.code}';
      final code = formatInviteCode(invite.code);
      expect(find.text(vi.inviteCreatedTitle(vi.roleEditor)), findsOneWidget);
      expect(find.text(link), findsOneWidget);
      expect(find.text(code), findsOneWidget);
      expect(find.text(vi.inviteSingleUse(7)), findsOneWidget);

      expect(sharer.texts, hasLength(1));
      expect(
        sharer.texts.single,
        vi.inviteShareMessage(testHouseholdName, vi.roleEditor, link, code, 7),
      );
      expect(sharer.texts.single, contains('hết hạn sau 7 ngày'));

      // "Chia sẻ" opens it again on demand.
      await tester.tap(inSheet(find.text(vi.inviteShareAction)));
      await tester.pumpAndSettle();
      expect(sharer.texts, hasLength(2));

      // "Xong": the new invite is pending, with 7 days left.
      await tester.tap(inSheet(find.text(vi.inviteDoneAction)));
      await tester.pumpAndSettle();
      expect(find.byType(InviteSheet), findsNothing);
      expect(find.text(vi.inviteRemainingDays(7)), findsOneWidget);
      expect(find.text(vi.inviteRevokeAction), findsOneWidget);
    });

    testWidgets('a viewer invite', (tester) async {
      final members = FakeMembersRepository();
      await pumpMembers(tester, members: members);
      await createInvite(tester, vi, role: HouseholdRole.viewer);
      expect(members.created.single.role, HouseholdRole.viewer);
      expect(find.text(vi.inviteCreatedTitle(vi.roleViewer)), findsOneWidget);
    });

    testWidgets('waiting for the server: "Đang tạo Lời mời…"', (tester) async {
      final members = FakeMembersRepository()..hold = Completer<void>();
      await pumpMembers(tester, members: members);
      await tester.tap(find.text(vi.inviteCreateAction));
      await tester.pumpAndSettle();
      await tester.tap(inSheet(find.text(vi.roleEditor)));
      await tester.pump();
      await tester.pump();

      expect(find.text(vi.inviteCreating), findsOneWidget);
      expect(find.text(vi.inviteCodeLabel), findsNothing);

      members.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.text(vi.inviteCodeLabel), findsOneWidget);
    });

    testWidgets('offline: no link or code, "Thử lại" makes a new invite', (
      tester,
    ) async {
      final members = FakeMembersRepository()
        ..createResult = (_) => const Err(NetworkRequiredFailure());
      final sharer = FakeTextSharer();
      await pumpMembers(tester, members: members, sharer: sharer);
      await createInvite(tester, vi);

      expect(find.text(vi.inviteNetworkRequired), findsOneWidget);
      expect(find.text(vi.inviteCodeLabel), findsNothing);
      expect(find.text(vi.inviteLinkLabel), findsNothing);
      expect(sharer.texts, isEmpty);

      members.createResult = (_) => const Ok(null);
      await tester.tap(inSheet(find.text(vi.authTryAgain)));
      await tester.pumpAndSettle();

      expect(members.created, hasLength(2));
      expect(members.created.last.role, HouseholdRole.editor);
      expect(members.created.last.id, isNot(members.created.first.id));
      expect(members.created.last.code, isNot(members.created.first.code));
      expect(
        find.text(formatInviteCode(members.created.last.code)),
        findsOneWidget,
      );
      expect(sharer.texts, hasLength(1));
    });

    testWidgets('refused by the rules: the failure message, no retry', (
      tester,
    ) async {
      final members = FakeMembersRepository()
        ..createResult = (_) => const Err(PermissionDeniedFailure());
      await pumpMembers(tester, members: members);
      await createInvite(tester, vi);

      expect(find.text(vi.failurePermissionDenied), findsOneWidget);
      expect(find.text(vi.authTryAgain), findsNothing);
      expect(find.text(vi.inviteCodeLabel), findsNothing);
    });

    testWidgets('share sheet fails: code stays, "Sao chép" copies the text', (
      tester,
    ) async {
      final clipboard = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final members = FakeMembersRepository();
      final sharer = FakeTextSharer()..opens = false;
      await pumpMembers(tester, members: members, sharer: sharer);
      await createInvite(tester, vi);

      final code = formatInviteCode(members.created.single.code);
      expect(find.text(code), findsOneWidget);
      // The automatic share failed (on web it runs outside the tap that
      // allows Web Share): nothing is said.
      expect(sharer.texts, hasLength(1));
      expect(find.text(vi.inviteShareFailed), findsNothing);

      // "Chia sẻ" tapped and failing: now it says so.
      await tester.tap(inSheet(find.text(vi.inviteShareAction)));
      await tester.pumpAndSettle();
      expect(sharer.texts, hasLength(2));
      expect(find.text(vi.inviteShareFailed), findsOneWidget);

      await tester.tap(inSheet(find.text(vi.inviteCopyAction)));
      await tester.pumpAndSettle();
      expect(clipboard, [sharer.texts.last]);
      expect(clipboard.single, contains(code));
      expect(find.text(vi.inviteCopied), findsOneWidget);
    });

    testWidgets('no web address: only the code, in the message too', (
      tester,
    ) async {
      final members = FakeMembersRepository();
      final sharer = FakeTextSharer();
      await pumpMembers(
        tester,
        members: members,
        sharer: sharer,
        withInviteOrigin: false,
      );
      await createInvite(tester, vi);

      final code = formatInviteCode(members.created.single.code);
      expect(find.text(vi.inviteLinkLabel), findsNothing);
      expect(find.text(code), findsOneWidget);
      expect(
        sharer.texts.single,
        vi.inviteShareMessageNoLink(testHouseholdName, vi.roleEditor, code, 7),
      );
      expect(sharer.texts.single, isNot(contains('http')));
    });
  });

  group('pending invites', () {
    testWidgets('show their role and the time left, newest first', (
      tester,
    ) async {
      await pumpMembers(
        tester,
        members: FakeMembersRepository(
          invites: [
            testInvite(id: 'old', age: const Duration(days: 6, hours: 20)),
            testInvite(
              id: 'new',
              role: HouseholdRole.viewer,
              age: const Duration(days: 2),
            ),
            testInvite(id: 'expired', age: const Duration(days: 7)),
            Invite(
              id: 'revoked',
              role: HouseholdRole.editor,
              createdAt: testNow,
              revokedAt: testNow,
            ),
          ],
        ),
      );

      final days = find.text(vi.inviteRemainingDays(5));
      final hours = find.text(vi.inviteRemainingHours(4));
      expect(days, findsOneWidget);
      expect(hours, findsOneWidget);
      expect(find.text(vi.inviteRevokeAction), findsNWidgets(2));
      expect(tester.getTopLeft(days).dy, lessThan(tester.getTopLeft(hours).dy));
      expect(find.text(vi.pendingInvitesEmpty), findsNothing);
    });

    testWidgets('a failed read says so, with no endless progress ring', (
      tester,
    ) async {
      final members = FakeMembersRepository()
        ..invitesError = StateError('down');
      await pumpMembers(tester, members: members);

      expect(find.text(vi.pendingInvitesHeading), findsOneWidget);
      expect(find.text(vi.pendingInvitesLoadFailed), findsOneWidget);
      expect(find.text(vi.membersLoadFailed), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      // The members still show.
      expect(find.text('Lan'), findsOneWidget);
    });

    for (final (ack, message) in [
      (WriteAck.confirmed, 'Đã thu hồi Lời mời'),
      (WriteAck.queued, 'Lời mời sẽ bị thu hồi khi có mạng'),
    ]) {
      testWidgets('"Thu hồi" asks first, then revokes (${ack.name})', (
        tester,
      ) async {
        final members = FakeMembersRepository(invites: [testInvite()])
          ..revokeResult = Ok(ack);
        await pumpMembers(tester, members: members);

        await tester.tap(find.text(vi.inviteRevokeAction));
        await tester.pumpAndSettle();
        expect(find.byType(ConfirmDialog), findsOneWidget);
        expect(find.text(vi.inviteRevokeTitle), findsOneWidget);
        expect(find.text(vi.inviteRevokeBody), findsOneWidget);

        // "Huỷ" changes nothing.
        await tester.tap(find.text(vi.commonCancel));
        await tester.pumpAndSettle();
        expect(members.revoked, isEmpty);
        expect(find.text(vi.inviteRemainingDays(7)), findsOneWidget);

        await tester.tap(find.text(vi.inviteRevokeAction));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(ConfirmDialog),
            matching: find.text(vi.inviteRevokeAction),
          ),
        );
        await tester.pumpAndSettle();

        expect(members.revoked, [
          (householdId: testHouseholdId, inviteId: 'invite-1'),
        ]);
        expect(find.text(vi.inviteRemainingDays(7)), findsNothing);
        expect(find.text(vi.pendingInvitesEmpty), findsOneWidget);
        expect(find.text(message), findsOneWidget);
      });
    }

    testWidgets('a refused revoke says why and keeps the invite', (
      tester,
    ) async {
      final members = FakeMembersRepository(invites: [testInvite()])
        ..revokeResult = const Err(PermissionDeniedFailure());
      await pumpMembers(tester, members: members);

      await tester.tap(find.text(vi.inviteRevokeAction));
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.inviteRevokeAction).last);
      await tester.pumpAndSettle();

      expect(find.text(vi.failurePermissionDenied), findsOneWidget);
      expect(find.text(vi.inviteRemainingDays(7)), findsOneWidget);
    });
  });

  group('Rời Hộ (Story 2.7)', () {
    /// The members with the user ("Minh") as [role].
    List<HouseholdMember> membersAs(HouseholdRole role) => [
      for (final member in testMembers)
        if (member.uid == testOwnerMember.uid)
          HouseholdMember(
            uid: member.uid,
            displayName: member.displayName,
            role: role,
            status: member.status,
          )
        else if (member.role == HouseholdRole.editor)
          HouseholdMember(
            uid: member.uid,
            displayName: member.displayName,
            role: HouseholdRole.owner,
            status: member.status,
          )
        else
          member,
    ];

    Finder leaveButton(AppLocalizations l10n) => find.ancestor(
      of: find.text(l10n.leaveHouseholdAction),
      matching: find.byType(DangerTonalButton),
    );

    Finder inDialog(Finder finder) =>
        find.descendant(of: find.byType(ConfirmDialog), matching: finder);

    Future<void> tapLeave(WidgetTester tester, AppLocalizations l10n) async {
      final leave = find.byKey(const ValueKey('leave-household'));
      await tester.ensureVisible(leave);
      await tester.pumpAndSettle();
      await tester.tap(leave);
      await tester.pumpAndSettle();
    }

    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      testWidgets('${role.wireName}: "Rời Hộ" in error at the end asks first; '
          'the dialog says the private funds go for good and to export '
          'first', (tester) async {
        final members = FakeMembersRepository(members: membersAs(role));
        await pumpMembers(
          tester,
          members: members,
          households: FakeHouseholdRepository.owner(testHousehold(role: role)),
        );

        expect(leaveButton(vi), findsOneWidget);
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('leave-household'))).dy,
          greaterThan(tester.getTopLeft(find.text(vi.membersUnnamed)).dy),
        );
        final style = DefaultTextStyle.of(
          tester.element(
            find.descendant(
              of: find.byKey(const ValueKey('leave-household')),
              matching: find.text(vi.leaveHouseholdAction),
            ),
          ),
        ).style;
        expect(style.color, AppColors.defaultLight.onDangerTonal);

        await tapLeave(tester, vi);
        expect(
          inDialog(find.text(vi.leaveHouseholdTitle(testHouseholdName))),
          findsOneWidget,
        );
        expect(inDialog(find.text(vi.leaveHouseholdBody)), findsOneWidget);
        expect(vi.leaveHouseholdBody, contains('xoá hẳn'));
        expect(vi.leaveHouseholdBody, contains('kể cả bạn'));
        expect(vi.leaveHouseholdBody, contains('xuất ra file'));
        expect(members.leaves, isEmpty);

        await tester.tap(inDialog(find.text(vi.commonCancel)));
        await tester.pumpAndSettle();
        expect(find.byType(ConfirmDialog), findsNothing);
        expect(members.leaves, isEmpty);
      });
    }

    testWidgets('confirmed: leaveHousehold is sent, then the device is '
        'cleared, without a snackbar', (tester) async {
      final members = FakeMembersRepository(
        members: membersAs(HouseholdRole.editor),
      );
      final localData = FakeLocalDataRepository();
      await pumpShell(
        tester,
        location: _membersPath,
        members: members,
        localData: localData,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
      );

      await tapLeave(tester, vi);
      await tester.tap(inDialog(find.text(vi.leaveHouseholdAction)));
      await tester.pumpAndSettle();

      expect(members.leaves, [testHouseholdId]);
      expect(localData.clears, 1);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('changes of this household waiting: the dialog says how '
        'many go, "Bỏ thay đổi và rời Hộ" leaves and drops them', (
      tester,
    ) async {
      final members = FakeMembersRepository(
        members: membersAs(HouseholdRole.editor),
      );
      final pending = MemoryPendingChangesRepository(
        count: 2,
        householdId: testHouseholdId,
      )..setCount(MemoryPendingChangesRepository.someHousehold, 1);
      final localData = FakeLocalDataRepository();
      await pumpShell(
        tester,
        location: _membersPath,
        members: members,
        localData: localData,
        pendingChanges: pending,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
      );

      await tapLeave(tester, vi);
      expect(
        inDialog(find.textContaining(vi.leaveHouseholdBody)),
        findsOneWidget,
      );
      expect(
        inDialog(find.textContaining(vi.leaveHouseholdPendingBody(2))),
        findsOneWidget,
      );
      expect(inDialog(find.text(vi.leaveHouseholdAction)), findsNothing);
      expect(pending.discards, isEmpty);

      await tester.tap(inDialog(find.text(vi.leaveHouseholdDiscardAndLeave)));
      await tester.pump();
      await tester.pump();

      expect(members.leaves, [testHouseholdId]);
      expect(pending.discards, [testHouseholdId]);
      // The change of the other household still waits: no clearing yet.
      expect(localData.clears, 0);
      pending.setCount(MemoryPendingChangesRepository.someHousehold, 0);
      await tester.pumpAndSettle();
      expect(localData.clears, 1);
    });

    testWidgets('refused changes of this household: the dialog says how '
        'many are dropped (Story 3.12)', (tester) async {
      await pumpShell(
        tester,
        location: _membersPath,
        members: FakeMembersRepository(
          members: membersAs(HouseholdRole.editor),
        ),
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
        overrides: [
          syncIssuesOverride(
            MemorySyncIssuesRepository(
              issues: SyncIssues(
                rejected: [
                  refusedChange('w1', announced: true),
                  refusedChange('w2', announced: true),
                  refusedChange('w3', householdId: 'other', announced: true),
                ],
              ),
            ),
          ),
        ],
      );

      await tapLeave(tester, vi);
      expect(
        inDialog(find.textContaining(vi.householdExitRejectedBody(2))),
        findsOneWidget,
      );
      expect(
        inDialog(find.text(vi.leaveHouseholdDiscardAndLeave)),
        findsOneWidget,
      );
    });

    testWidgets('a leave that fails drops nothing', (tester) async {
      final members = FakeMembersRepository(
        members: membersAs(HouseholdRole.editor),
      )..leaveResult = const Err(NetworkRequiredFailure());
      final pending = MemoryPendingChangesRepository(
        count: 2,
        householdId: testHouseholdId,
      );
      await pumpShell(
        tester,
        location: _membersPath,
        members: members,
        pendingChanges: pending,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
      );

      await tapLeave(tester, vi);
      await tester.tap(inDialog(find.text(vi.leaveHouseholdDiscardAndLeave)));
      await tester.pumpAndSettle();

      expect(members.leaves, [testHouseholdId]);
      expect(pending.discards, isEmpty);
      expect(pending.count, 2);
    });

    testWidgets('while it is on its way: the button is off with a progress '
        'ring', (tester) async {
      final hold = Completer<void>();
      final members = FakeMembersRepository(
        members: membersAs(HouseholdRole.viewer),
      )..hold = hold;
      await pumpMembers(
        tester,
        members: members,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.viewer),
        ),
      );

      await tapLeave(tester, vi);
      await tester.tap(inDialog(find.text(vi.leaveHouseholdAction)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        tester.widget<DangerTonalButton>(leaveButton(vi)).onPressed,
        isNull,
      );
      expect(
        find.descendant(
          of: leaveButton(vi),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      hold.complete();
      await tester.pumpAndSettle();
      expect(members.leaves, hasLength(1));
    });

    testWidgets('offline: "Cần mạng để rời Hộ", and "Thử lại" sends it again', (
      tester,
    ) async {
      final members = FakeMembersRepository(
        members: membersAs(HouseholdRole.editor),
      )..leaveResult = const Err(NetworkRequiredFailure());
      final localData = FakeLocalDataRepository();
      await pumpShell(
        tester,
        location: _membersPath,
        members: members,
        localData: localData,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
      );

      await tapLeave(tester, vi);
      await tester.tap(inDialog(find.text(vi.leaveHouseholdAction)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(vi.leaveHouseholdNetworkRequired),
        ),
        findsOneWidget,
      );
      expect(localData.clears, 0);
      expect(
        tester.widget<DangerTonalButton>(leaveButton(vi)).onPressed,
        isNotNull,
      );

      members.leaveResult = const Ok(null);
      await tester.tap(find.text(vi.authTryAgain));
      await tester.pumpAndSettle();
      expect(members.leaves, hasLength(2));
      expect(localData.clears, 1);
    });

    testWidgets('offline, then S21 closes: "Thử lại" still sends it again', (
      tester,
    ) async {
      final members = FakeMembersRepository(
        members: membersAs(HouseholdRole.editor),
      )..leaveResult = const Err(NetworkRequiredFailure());
      final router = await pumpShell(
        tester,
        location: _membersPath,
        members: members,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
      );

      await tapLeave(tester, vi);
      await tester.tap(inDialog(find.text(vi.leaveHouseholdAction)));
      await tester.pumpAndSettle();
      expect(find.text(vi.leaveHouseholdNetworkRequired), findsOneWidget);

      router.go('/book');
      await tester.pumpAndSettle();
      expect(find.byType(MembersScreenBody), findsNothing);
      expect(find.text(vi.authTryAgain), findsOneWidget);

      members.leaveResult = const Ok(null);
      await tester.tap(find.text(vi.authTryAgain));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(members.leaves, hasLength(2));
    });

    testWidgets('another failure shows its message, without "Thử lại"', (
      tester,
    ) async {
      final members = FakeMembersRepository(
        members: membersAs(HouseholdRole.editor),
      )..leaveResult = const Err(ConflictFailure());
      await pumpMembers(
        tester,
        members: members,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
      );

      await tapLeave(tester, vi);
      await tester.tap(inDialog(find.text(vi.leaveHouseholdAction)));
      await tester.pumpAndSettle();

      expect(find.text(vi.failureConflict), findsOneWidget);
      expect(find.text(vi.authTryAgain), findsNothing);
    });

    testWidgets('the owner with others: "Chọn Chủ hộ mới" lists the others; '
        'one tap opens their S22', (tester) async {
      final members = FakeMembersRepository();
      final router = await pumpShell(
        tester,
        location: _membersPath,
        members: members,
      );

      await tapLeave(tester, vi);
      expect(find.byType(ConfirmDialog), findsNothing);
      final sheet = find.byType(LeaveOwnerSheet);
      expect(sheet, findsOneWidget);
      Finder inOwnerSheet(Finder finder) =>
          find.descendant(of: sheet, matching: finder);
      expect(inOwnerSheet(find.text(vi.leaveOwnerTitle)), findsOneWidget);
      expect(inOwnerSheet(find.text(vi.leaveOwnerBody)), findsOneWidget);
      expect(inOwnerSheet(find.text('Lan')), findsOneWidget);
      expect(inOwnerSheet(find.text(vi.membersUnnamed)), findsOneWidget);
      expect(inOwnerSheet(find.textContaining('Minh')), findsNothing);
      expect(inOwnerSheet(find.byType(TwoLineRow)), findsNWidgets(2));

      await tester.tap(inOwnerSheet(find.text('Lan')));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(currentPath(router), '/household/members/uid-lan');
      expect(find.text(vi.transferOwnershipAction), findsOneWidget);
      expect(members.leaves, isEmpty);
    });

    testWidgets('the owner alone: "Rời Hộ" leads to deleting the household '
        '(Story 5.3)', (tester) async {
      await pumpMembers(
        tester,
        members: FakeMembersRepository(members: const [testOwnerMember]),
      );
      expect(find.text('Minh (Bạn)'), findsOneWidget);
      expect(find.byKey(const ValueKey('leave-household')), findsOneWidget);
      expect(find.byKey(const ValueKey('delete-household')), findsOneWidget);
    });

    testWidgets('not while the members cannot be read', (tester) async {
      await pumpMembers(
        tester,
        members: FakeMembersRepository()..membersError = StateError('down'),
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
      );
      expect(find.byKey(const ValueKey('leave-household')), findsNothing);
    });

    testWidgets('in English', (tester) async {
      await pumpMembers(
        tester,
        locale: const Locale('en'),
        members: FakeMembersRepository(
          members: membersAs(HouseholdRole.editor),
        ),
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
      );
      await tapLeave(tester, en);
      expect(
        inDialog(find.text(en.leaveHouseholdTitle(testHouseholdName))),
        findsOneWidget,
      );
      expect(inDialog(find.text(en.leaveHouseholdBody)), findsOneWidget);
    });
    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('200% text at 360 in $locale: the leave dialog and the '
          'owner sheet fit', (tester) async {
        final l10n = locale.languageCode == 'en' ? en : vi;
        await pumpMembers(
          tester,
          locale: locale,
          textScale: 2,
          members: FakeMembersRepository(
            members: membersAs(HouseholdRole.editor),
          ),
          households: FakeHouseholdRepository.owner(
            testHousehold(role: HouseholdRole.editor),
          ),
        );
        await tapLeave(tester, l10n);
        expect(tester.takeException(), isNull);
        final confirm = inDialog(find.text(l10n.leaveHouseholdAction));
        await tester.ensureVisible(confirm);
        expect(confirm.hitTestable(), findsOneWidget);
        await tester.tap(inDialog(find.text(l10n.commonCancel)));
        await tester.pumpAndSettle();

        await pumpMembers(tester, locale: locale, textScale: 2);
        await tapLeave(tester, l10n);
        expect(tester.takeException(), isNull);
        expect(find.byType(LeaveOwnerSheet), findsOneWidget);
      });
    }
  });

  group('Xoá Hộ (Story 5.3)', () {
    final deletedAt = DateTime.utc(2026, 11, 20);

    /// Two live accounts and two live transactions, one of each deleted.
    LedgerSnapshot deleteLedger() => LedgerSnapshot(
      accounts: [
        account('acc-1'),
        account('acc-2'),
        account('acc-3', deletedAt: deletedAt),
      ],
      transactions: [
        expense('tx-1', amount: vnd(1000), account: owned('acc-1')),
        income('tx-2', amount: vnd(2000), account: owned('acc-2')),
        expense('tx-3', amount: vnd(3000), deletedAt: deletedAt),
      ],
    );

    Finder deleteButton() => find.byKey(const ValueKey('delete-household'));
    Finder step1() => find.byKey(const ValueKey('delete-household-step-1'));
    Finder step2() => find.byKey(const ValueKey('delete-household-step-2'));
    Finder confirm() => find.byKey(const ValueKey('delete-household-confirm'));
    Finder inStep(Finder step, Finder finder) =>
        find.descendant(of: step, matching: finder);

    /// S21 as the owner, signed in with [auth], with [ledger] and [pending].
    Future<GoRouter> pumpOwner(
      WidgetTester tester, {
      FakeMembersRepository? members,
      FakeAuthService? auth,
      TestLedger? ledger,
      MemoryPendingChangesRepository? pending,
      FakeLocalDataRepository? localData,
      HouseholdMembersRepository? repository,
      ConnectivityService? connectivity,
      Override? ledgerOverride,
      List<Override> overrides = const [],
      Locale locale = fallbackLocale,
      double textScale = 1,
    }) => pumpShell(
      tester,
      location: _membersPath,
      members: repository ?? members ?? FakeMembersRepository(),
      auth: auth,
      pendingChanges: pending,
      localData: localData,
      connectivity: connectivity,
      locale: locale,
      textScale: textScale,
      overrides: [
        ledgerOverride ?? (ledger ?? TestLedger(deleteLedger())).override,
        ...overrides,
      ],
    );

    Future<void> tapDelete(WidgetTester tester) async {
      await tester.ensureVisible(deleteButton());
      await tester.pumpAndSettle();
      await tester.tap(deleteButton());
      await tester.pumpAndSettle();
    }

    Future<void> toStep2(WidgetTester tester) async {
      await tapDelete(tester);
      await tester.tap(find.byKey(const ValueKey('delete-household-continue')));
      await tester.pumpAndSettle();
    }

    testWidgets('the owner has "Xoá Hộ" in error at the end, next to "Rời '
        'Hộ"', (tester) async {
      await pumpOwner(tester);

      expect(deleteButton(), findsOneWidget);
      expect(
        find.descendant(
          of: deleteButton(),
          matching: find.text(vi.deleteHouseholdAction),
        ),
        findsOneWidget,
      );
      final text = find.descendant(
        of: deleteButton(),
        matching: find.text(vi.deleteHouseholdAction),
      );
      expect(
        DefaultTextStyle.of(tester.element(text)).style.color,
        AppColors.defaultLight.onDangerTonal,
      );
      expect(find.byKey(const ValueKey('leave-household')), findsOneWidget);
    });

    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      testWidgets('${role.wireName}: no "Xoá Hộ"', (tester) async {
        await pumpMembers(
          tester,
          households: FakeHouseholdRepository.owner(testHousehold(role: role)),
        );
        expect(find.byKey(const ValueKey('leave-household')), findsOneWidget);
        expect(deleteButton(), findsNothing);
        expect(find.byKey(const ValueKey('delete-household')), findsNothing);
      });
    }

    testWidgets('step 1 says how many members, transactions and accounts go, '
        'what else, that nothing comes back, the 14 days and to export '
        'first; "Huỷ" is focused first and deletes nothing', (tester) async {
      final members = FakeMembersRepository();
      await pumpOwner(tester, members: members);

      await tapDelete(tester);

      expect(step1(), findsOneWidget);
      expect(
        inStep(step1(), find.text(vi.deleteHouseholdTitle(testHouseholdName))),
        findsOneWidget,
      );
      final body = [
        vi.deleteHouseholdMembersBody(3),
        vi.deleteHouseholdDataBody(
          vi.deleteHouseholdTransactionCount(2),
          vi.deleteHouseholdAccountCount(2),
        ),
        vi.deleteHouseholdKeepBody,
      ].join('\n\n');
      expect(inStep(step1(), find.text(body)), findsOneWidget);
      expect(body, contains('3 Thành viên'));
      expect(body, contains('2 Giao dịch, 2 Tài khoản tiền'));
      expect(body, contains('Danh mục, Mẫu, lịch sử sửa và Tài khoản riêng'));
      expect(body, contains('14 ngày'));
      expect(body, contains('xuất ra file'));
      expect(body, isNot(contains(vi.deleteHouseholdOnlyMemberBody)));
      final cancel = tester.widget<TextButton>(
        find.ancestor(
          of: inStep(step1(), find.text(vi.commonCancel)),
          matching: find.byType(TextButton),
        ),
      );
      expect(cancel.autofocus, isTrue);

      await tester.tap(inStep(step1(), find.text(vi.commonCancel)));
      await tester.pumpAndSettle();
      expect(step1(), findsNothing);
      expect(step2(), findsNothing);
      expect(members.deletions, isEmpty);
    });

    testWidgets('step 1 while the ledger loads: no numbers', (tester) async {
      await pumpOwner(
        tester,
        ledger: TestLedger(deleteLedger(), loaded: false),
      );

      await tapDelete(tester);

      expect(
        inStep(step1(), find.textContaining(vi.deleteHouseholdDataBodyUnknown)),
        findsOneWidget,
      );
      expect(inStep(step1(), find.textContaining('2 Giao dịch')), findsNothing);
    });

    testWidgets('the owner alone sees "Rời Hộ" and "Xoá Hộ"; both open the '
        'same flow, "Rời Hộ" saying that leaving is deleting', (tester) async {
      final members = FakeMembersRepository(members: const [testOwnerMember]);
      await pumpOwner(tester, members: members);
      expect(find.byKey(const ValueKey('leave-household')), findsOneWidget);
      expect(deleteButton(), findsOneWidget);

      final leave = find.byKey(const ValueKey('leave-household'));
      await tester.ensureVisible(leave);
      await tester.tap(leave);
      await tester.pumpAndSettle();
      expect(step1(), findsOneWidget);
      expect(find.byType(LeaveOwnerSheet), findsNothing);
      expect(
        inStep(step1(), find.textContaining(vi.deleteHouseholdOnlyMemberBody)),
        findsOneWidget,
      );
      expect(
        inStep(step1(), find.textContaining(vi.deleteHouseholdMembersBody(1))),
        findsOneWidget,
      );
      await tester.tap(inStep(step1(), find.text(vi.commonCancel)));
      await tester.pumpAndSettle();

      await tapDelete(tester);
      expect(
        inStep(step1(), find.textContaining(vi.deleteHouseholdOnlyMemberBody)),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('delete-household-continue')));
      await tester.pumpAndSettle();
      await tester.tap(confirm());
      await tester.pumpAndSettle();
      expect(members.deletions, [testHouseholdId]);
      expect(members.leaves, isEmpty);
    });

    testWidgets('step 2 after a recent sign-in: "Xoá hẳn Hộ …?", "Xoá Hộ" '
        'sends deleteHousehold, then the device is cleared without a '
        'snackbar or the notice', (tester) async {
      final members = FakeMembersRepository();
      final auth = FakeAuthService.signedIn()
        ..lastSignIn = testNow.subtract(const Duration(minutes: 3));
      final localData = FakeLocalDataRepository();
      await pumpOwner(
        tester,
        members: members,
        auth: auth,
        localData: localData,
      );

      await toStep2(tester);

      expect(step1(), findsNothing);
      expect(
        inStep(
          step2(),
          find.text(vi.deleteHouseholdFinalTitle(testHouseholdName)),
        ),
        findsOneWidget,
      );
      expect(
        inStep(step2(), find.text(vi.deleteHouseholdFinalBody)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: confirm(),
          matching: find.text(vi.deleteHouseholdAction),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('delete-household-password')),
        findsNothing,
      );

      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(members.deletions, [testHouseholdId]);
      expect(auth.calls, isEmpty);
      expect(localData.clears, 1);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('step 2 while the deletion runs: both buttons off, a '
        'progress ring', (tester) async {
      final hold = Completer<void>();
      final members = FakeMembersRepository()..hold = hold;
      await pumpOwner(tester, members: members);

      await toStep2(tester);
      await tester.tap(confirm());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.widget<TextButton>(confirm()).onPressed, isNull);
      expect(
        inStep(step2(), find.byType(CircularProgressIndicator)),
        findsOneWidget,
      );

      // Neither the barrier nor "back" closes it while the call runs.
      await tester.tapAt(const Offset(4, 4));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(step2(), findsOneWidget);

      hold.complete();
      await tester.pumpAndSettle();
      expect(members.deletions, hasLength(1));
    });

    testWidgets('changes of this household waiting: both steps say how many '
        'go, and the button is "Bỏ thay đổi và xoá Hộ"', (tester) async {
      final pending = MemoryPendingChangesRepository(
        count: 2,
        householdId: testHouseholdId,
      );
      await pumpOwner(tester, pending: pending);

      await tapDelete(tester);
      expect(
        inStep(step1(), find.textContaining(vi.deleteHouseholdPendingBody(2))),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('delete-household-continue')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: confirm(),
          matching: find.text(vi.deleteHouseholdDiscardAndDelete),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a Google sign-in 10 minutes old: "Đăng nhập lại và xoá" '
        'signs in again with Google, then deletes', (tester) async {
      final members = FakeMembersRepository();
      final auth = FakeAuthService.signedIn()
        ..lastSignIn = testNow.subtract(const Duration(minutes: 10));
      await pumpOwner(tester, members: members, auth: auth);

      await toStep2(tester);

      expect(
        inStep(
          step2(),
          find.text(
            [
              vi.deleteHouseholdFinalBody,
              vi.deleteHouseholdReauthBody,
            ].join('\n\n'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: confirm(),
          matching: find.text(vi.deleteHouseholdReauthAction),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('delete-household-password')),
        findsNothing,
      );

      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(auth.calls.map((c) => c.method), [FakeAuthMethod.reauthGoogle]);
      expect(members.deletions, [testHouseholdId]);
    });

    testWidgets('a closed Google popup says nothing and deletes nothing', (
      tester,
    ) async {
      final members = FakeMembersRepository();
      final auth = FakeAuthService.signedIn()
        ..lastSignIn = null
        ..errorFor = ((_) => AuthError.cancelled);
      await pumpOwner(tester, members: members, auth: auth);

      await toStep2(tester);
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(auth.calls, hasLength(1));
      expect(members.deletions, isEmpty);
      expect(step2(), findsOneWidget);
      expect(
        find.byKey(const ValueKey('delete-household-error')),
        findsNothing,
      );
      expect(tester.widget<TextButton>(confirm()).onPressed, isNotNull);
    });

    testWidgets('an email account: a password field; a wrong password says '
        'so in the dialog and sends nothing; the right one deletes', (
      tester,
    ) async {
      final members = FakeMembersRepository();
      final auth = FakeAuthService.signedIn()
        ..lastSignIn = testNow.subtract(const Duration(minutes: 10))
        ..method = SignInMethod.email
        ..errorFor = ((call) =>
            call.password == 'right-pass' ? null : AuthError.wrongCredentials);
      await pumpOwner(tester, members: members, auth: auth);

      await toStep2(tester);
      final password = find.byKey(const ValueKey('delete-household-password'));
      expect(password, findsOneWidget);

      await tester.tap(confirm());
      await tester.pumpAndSettle();
      expect(find.text(vi.authPasswordRequired), findsOneWidget);
      expect(auth.calls, isEmpty);

      await tester.enterText(
        find.descendant(of: password, matching: find.byType(TextField)),
        'wrong-pass',
      );
      await tester.tap(confirm());
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('delete-household-error')),
          matching: find.text(vi.deleteHouseholdWrongPassword),
        ),
        findsOneWidget,
      );
      expect(members.deletions, isEmpty);

      await tester.enterText(
        find.descendant(of: password, matching: find.byType(TextField)),
        'right-pass',
      );
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(auth.calls.map((c) => c.password), ['wrong-pass', 'right-pass']);
      expect(
        auth.calls.map((c) => c.method),
        everyElement(FakeAuthMethod.reauthEmail),
      );
      expect(members.deletions, [testHouseholdId]);
    });

    testWidgets('the server asks for a recent sign-in: the dialog asks to '
        'sign in again, then deletes', (tester) async {
      final members = FakeMembersRepository()
        ..deleteResult = (call) => call == 1
            ? const Err(RecentSignInRequiredFailure())
            : const Ok(null);
      final auth = FakeAuthService.signedIn();
      await pumpOwner(tester, members: members, auth: auth);

      await toStep2(tester);
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(members.deletions, hasLength(1));
      expect(step2(), findsOneWidget);
      expect(
        find.descendant(
          of: confirm(),
          matching: find.text(vi.deleteHouseholdReauthAction),
        ),
        findsOneWidget,
      );
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(auth.calls.map((c) => c.method), [FakeAuthMethod.reauthGoogle]);
      expect(members.deletions, hasLength(2));
      expect(step2(), findsNothing);
    });

    testWidgets('no connection: "Cần mạng để xoá Hộ." with "Thử lại", which '
        'sends it again', (tester) async {
      final members = FakeMembersRepository()
        ..deleteResult = (call) =>
            call == 1 ? const Err(NetworkRequiredFailure()) : const Ok(null);
      final localData = FakeLocalDataRepository();
      await pumpOwner(tester, members: members, localData: localData);

      await toStep2(tester);
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(step2(), findsNothing);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(vi.deleteHouseholdNetworkRequired),
        ),
        findsOneWidget,
      );
      expect(localData.clears, 0);
      expect(
        tester.widget<DangerTonalButton>(deleteButton()).onPressed,
        isNotNull,
      );

      await tester.tap(find.text(vi.authTryAgain));
      await tester.pumpAndSettle();
      expect(members.deletions, hasLength(2));
      expect(localData.clears, 1);
    });

    testWidgets('offline through the Firestore adapter: "Cần mạng để xoá Hộ." '
        'and no Command is called', (tester) async {
      final connectivity = FakeConnectivityService.offline();
      final repository = OfflineCommandsMembersRepository(
        FakeMembersRepository(),
        connectivity: connectivity,
      );
      await pumpOwner(
        tester,
        repository: repository,
        connectivity: connectivity,
      );

      await toStep2(tester);
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(find.text(vi.deleteHouseholdNetworkRequired), findsOneWidget);
      expect(find.text(vi.authTryAgain), findsOneWidget);
      expect(repository.functions.names, isEmpty);
      expect(repository.reporter.recorded, isEmpty);
    });

    testWidgets('another failure shows its message, without "Thử lại"', (
      tester,
    ) async {
      final members = FakeMembersRepository()
        ..deleteResult = (_) => const Err(PermissionDeniedFailure());
      await pumpOwner(tester, members: members);

      await toStep2(tester);
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(find.text(vi.failurePermissionDenied), findsOneWidget);
      expect(find.text(vi.authTryAgain), findsNothing);
    });

    testWidgets('step 1 when the ledger failed: no numbers, never "0 Giao '
        'dịch"', (tester) async {
      await pumpOwner(
        tester,
        ledgerOverride: ledgerStateProvider.overrideWith(
          (_) => Stream<LedgerState?>.error(StateError('down')),
        ),
      );

      await tapDelete(tester);

      expect(
        inStep(step1(), find.textContaining(vi.deleteHouseholdDataBodyUnknown)),
        findsOneWidget,
      );
      expect(
        inStep(
          step1(),
          find.textContaining(vi.deleteHouseholdTransactionCount(0)),
        ),
        findsNothing,
      );
    });

    testWidgets('refused changes of this household only: step 1 says how '
        'many go, step 2 is "Bỏ thay đổi và xoá Hộ"', (tester) async {
      await pumpOwner(
        tester,
        overrides: [
          syncIssuesOverride(
            MemorySyncIssuesRepository(
              issues: SyncIssues(
                rejected: [
                  refusedChange('w1', announced: true),
                  refusedChange('w2', announced: true),
                  refusedChange('w3', householdId: 'other', announced: true),
                ],
              ),
            ),
          ),
        ],
      );

      await tapDelete(tester);
      expect(
        inStep(step1(), find.textContaining(vi.householdExitRejectedBody(2))),
        findsOneWidget,
      );
      expect(
        inStep(step1(), find.textContaining(vi.deleteHouseholdPendingBody(2))),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('delete-household-continue')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: confirm(),
          matching: find.text(vi.deleteHouseholdDiscardAndDelete),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Google: the sign-in again starts in the tap itself, before '
        'anything is awaited (web popup rule)', (tester) async {
      final members = FakeMembersRepository();
      final auth = FakeAuthService.signedIn()..lastSignIn = null;
      await pumpOwner(tester, members: members, auth: auth);
      await toStep2(tester);

      tester.widget<TextButton>(confirm()).onPressed!();

      // No pump, no await: the call is already made.
      expect(auth.calls.map((c) => c.method), [FakeAuthMethod.reauthGoogle]);
      await tester.pumpAndSettle();
      expect(members.deletions, [testHouseholdId]);
    });

    testWidgets('while "Thử lại" sends it again: "Xoá Hộ" is off with a '
        'progress ring, "Rời Hộ" keeps its icon', (tester) async {
      final hold = Completer<void>();
      final members = FakeMembersRepository()
        ..deleteResult = (call) =>
            call == 1 ? const Err(NetworkRequiredFailure()) : const Ok(null);
      await pumpOwner(tester, members: members);

      await toStep2(tester);
      await tester.tap(confirm());
      await tester.pumpAndSettle();
      expect(find.text(vi.deleteHouseholdNetworkRequired), findsOneWidget);

      members.hold = hold;
      await tester.tap(find.text(vi.authTryAgain));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final leave = find.byKey(const ValueKey('leave-household'));
      expect(
        tester.widget<DangerTonalButton>(deleteButton()).onPressed,
        isNull,
      );
      expect(
        find.descendant(
          of: deleteButton(),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(tester.widget<DangerTonalButton>(leave).onPressed, isNull);
      expect(
        find.descendant(
          of: leave,
          matching: find.byIcon(Symbols.logout_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: leave,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );

      hold.complete();
      await tester.pumpAndSettle();
      expect(members.deletions, hasLength(2));
    });

    testWidgets('in English', (tester) async {
      await pumpOwner(tester, locale: const Locale('en'));

      await tapDelete(tester);
      expect(
        inStep(step1(), find.text(en.deleteHouseholdTitle(testHouseholdName))),
        findsOneWidget,
      );
      expect(
        inStep(step1(), find.textContaining(en.deleteHouseholdMembersBody(3))),
        findsOneWidget,
      );
      expect(en.deleteHouseholdTransactionCount(1), '1 transaction');
      await tester.tap(find.byKey(const ValueKey('delete-household-continue')));
      await tester.pumpAndSettle();
      expect(
        inStep(
          step2(),
          find.text(en.deleteHouseholdFinalTitle(testHouseholdName)),
        ),
        findsOneWidget,
      );
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('200% text at 360 in $locale: both steps fit, the password '
          'field included', (tester) async {
        final l10n = locale.languageCode == 'en' ? en : vi;
        final auth = FakeAuthService.signedIn()
          ..lastSignIn = null
          ..method = SignInMethod.email;
        await pumpOwner(
          tester,
          auth: auth,
          locale: locale,
          textScale: 2,
          pending: MemoryPendingChangesRepository(
            count: 2,
            householdId: testHouseholdId,
          ),
        );
        expect(tester.takeException(), isNull);

        await tapDelete(tester);
        expect(tester.takeException(), isNull);
        final goOn = find.byKey(const ValueKey('delete-household-continue'));
        await tester.ensureVisible(goOn);
        expect(goOn.hitTestable(), findsOneWidget);
        await tester.tap(goOn);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('delete-household-password')),
          findsOneWidget,
        );
        await tester.ensureVisible(confirm());
        expect(confirm().hitTestable(), findsOneWidget);
        expect(
          find.descendant(
            of: confirm(),
            matching: find.text(l10n.deleteHouseholdReauthAction),
          ),
          findsOneWidget,
        );
      });
    }
  });

  testWidgets('expanded: S21 next to the sidebar', (tester) async {
    await pumpMembers(
      tester,
      size: expandedSize,
      members: FakeMembersRepository(invites: [testInvite()]),
    );
    expect(find.byType(AppSidebarNav), findsOneWidget);
    expect(find.text('Minh (Bạn)'), findsOneWidget);
    expect(find.byKey(const ValueKey('members-invite')), findsOneWidget);
    expect(find.text(vi.inviteRemainingDays(7)), findsOneWidget);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('200% text at 360 in $locale: no overflow, sheet included', (
      tester,
    ) async {
      final l10n = locale.languageCode == 'en' ? en : vi;
      await pumpMembers(
        tester,
        locale: locale,
        textScale: 2,
        members: FakeMembersRepository(
          invites: [
            testInvite(),
            testInvite(id: 'i2', role: HouseholdRole.viewer),
          ],
        ),
      );
      expect(tester.takeException(), isNull);

      // The top bar button stays inside the window.
      final invite = find.byKey(const ValueKey('members-invite'));
      final screen = tester.getRect(find.byType(Scaffold).first);
      expect(screen.contains(tester.getCenter(invite)), isTrue);
      await tester.tap(invite);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(inSheet(find.text(l10n.roleEditor)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final done = inSheet(find.text(l10n.inviteDoneAction));
      await tester.ensureVisible(done);
      await tester.pumpAndSettle();
      expect(done.hitTestable(), findsOneWidget);
    });
  }

  testWidgets('S21 compact light golden: owner, one pending invite', (
    tester,
  ) async {
    await pumpMembers(
      tester,
      members: FakeMembersRepository(
        invites: [testInvite(age: const Duration(days: 1))],
      ),
    );
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/members_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('Leave and Delete household sit in the last group "Vùng nguy '
      'hiểm", under the invites, each with a one-line consequence', (
    tester,
  ) async {
    await pumpMembers(tester);
    final title = find.text(vi.dangerZoneTitle);
    expect(title, findsOneWidget);
    expect(
      tester.getSemantics(title),
      matchesSemantics(label: vi.dangerZoneTitle, isHeader: true),
    );
    expect(find.text(vi.dangerZoneLeaveHouseholdConsequence), findsOneWidget);
    expect(find.text(vi.dangerZoneDeleteHouseholdConsequence), findsOneWidget);
    final leave = find.byKey(const ValueKey('leave-household'));
    final delete = find.byKey(const ValueKey('delete-household'));
    final pending = find.text(vi.pendingInvitesHeading);
    expect(
      tester.getTopLeft(title).dy,
      greaterThan(tester.getTopLeft(pending).dy),
    );
    expect(
      tester.getTopLeft(delete).dy,
      greaterThan(tester.getTopLeft(leave).dy),
    );
    // "Tạo Lời mời" is on the top bar, never in the danger zone.
    expect(
      find.descendant(
        of: find.ancestor(of: leave, matching: find.byType(Column)).first,
        matching: find.byKey(const ValueKey('members-invite')),
      ),
      findsNothing,
    );
    // The same dialog as before opens.
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmDialog), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('S21 danger zone golden at ${(scale * 100).round()}%', (
      tester,
    ) async {
      await pumpMembers(tester, textScale: scale);
      final leave = find.byKey(const ValueKey('leave-household'));
      await tester.ensureVisible(leave);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/'
          'members_danger_zone_compact${scale == 1 ? '' : '_200'}.png',
        ),
      );
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  }

  testWidgets('offline through the Firestore adapter (Story 2.8): "Cần mạng" '
      'for a new invite at once, with "Thử lại", and nothing is written', (
    tester,
  ) async {
    final connectivity = FakeConnectivityService.offline();
    final members = OfflineCommandsMembersRepository(
      FakeMembersRepository(),
      connectivity: connectivity,
    );
    await pumpShell(
      tester,
      location: _membersPath,
      members: members,
      connectivity: connectivity,
    );
    await createInvite(tester, vi);

    expect(find.text(vi.inviteNetworkRequired), findsOneWidget);
    expect(inSheet(find.text(vi.authTryAgain)), findsOneWidget);
    expect(find.text(vi.inviteCodeLabel), findsNothing);
    expect(members.firestore.paths, isEmpty);
    expect(members.reporter.recorded, isEmpty);
  });
}
