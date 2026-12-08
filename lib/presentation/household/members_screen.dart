import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/household/invite_use_cases.dart';
import 'package:our_money/domain/household/member_exit.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/household/delete_household_flow.dart';
import 'package:our_money/presentation/household/household_exit_controller.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/household/members_providers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart'
    show HubLinkRow;
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Minimum height of a member or invite row of S21 (DESIGN `picker-sheet`
/// `rowMinHeight`); it grows with the text.
const double membersRowMinHeight = 56;

/// The content of S21, for `DestinationPage(body:)`.
Widget membersBody(BuildContext context, EdgeInsets padding) =>
    MembersScreenBody(padding: padding);

/// The name of [member] in the list: their display name or "Thành viên
/// chưa đặt tên", followed by "(Bạn)" when it is the signed-in user
/// ([isYou]).
String memberLabel(
  AppLocalizations l10n,
  HouseholdMember member, {
  required bool isYou,
}) {
  final name = member.displayName ?? l10n.membersUnnamed;
  return isYou ? l10n.membersYou(name) : name;
}

/// The time left on an invite as S21 shows it: "Còn {n} ngày" or "Còn {n}
/// giờ".
String inviteRemainingLabel(AppLocalizations l10n, InviteRemaining left) =>
    switch (left) {
      InviteRemainingDays(:final days) => l10n.inviteRemainingDays(days),
      InviteRemainingHours(:final hours) => l10n.inviteRemainingHours(hours),
    };

/// The text shared or copied for [invite] of household [householdName]:
/// the role, the link at [origin] when there is one, the code in groups,
/// and that it works once and expires after [inviteLifetime].
String inviteShareMessage(
  AppLocalizations l10n, {
  required String householdName,
  required CreatedInvite invite,
  required Uri? origin,
}) {
  final role = roleLabel(l10n, invite.role);
  final code = formatInviteCode(invite.code);
  final days = inviteLifetime.inDays;
  if (origin == null) {
    return l10n.inviteShareMessageNoLink(householdName, role, code, days);
  }
  final link = inviteLink(origin, invite.code).toString();
  return l10n.inviteShareMessage(householdName, role, link, code, days);
}

/// The buttons of S21 for the top bar (`DestinationPage.actions`, Story
/// 4.18): for the owner (`manage_members`) `person_add`, "Tạo Lời mời" (the
/// [InviteSheet]); nothing for anyone else.
class MembersActions extends ConsumerWidget {
  /// Creates the buttons.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(managedHouseholdIdProvider) == null) {
      return const SizedBox.shrink();
    }
    return IconButton(
      key: const ValueKey('members-invite'),
      tooltip: AppLocalizations.of(context).inviteCreateAction,
      icon: const Icon(Symbols.person_add_alt_rounded),
      onPressed: () => unawaited(showInviteSheet(context)),
    );
  }
}

/// S21 (FR-4, FR-5): the household's active members, and for the owner
/// (`manage_members`) the invites.
///
/// - Every role sees the members ([householdMembersProvider]), the owner
///   first, the user's own row with "(Bạn)". For the owner, the row of
///   every other member is a button with a chevron that opens S22
///   ([AppRoutes.memberDetail]), where roles change and ownership moves.
/// - The owner also gets "Tạo Lời mời" (the [InviteSheet], on the top bar
///   as [MembersActions] and in the empty list) and "Lời mời đang chờ": each
///   pending invite with its role, the time left and "Thu hồi", which asks
///   first ([ConfirmDialog]). For anyone else both
///   are hidden, not greyed out, and the invites are not read
///   ([pendingInvitesProvider]); they go as soon as the role changes.
/// - On expanded windows (no household hub), a row at the top opens
///   household settings (S23).
/// - At the end, once the members are read, "Rời Hộ" as [leaveOptionOf]
///   the user's role and the number of active members says, and "Xoá Hộ"
///   for the owner ([LeaveHouseholdSection]).
class MembersScreenBody extends ConsumerWidget {
  /// Creates the content, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final canManage = ref.watch(managedHouseholdIdProvider) != null;
    final members = ref.watch(householdMembersProvider);
    final uid = ref.watch(authStateProvider.select((a) => a.value?.uid));
    return SingleChildScrollView(
      padding: padding.add(
        const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
      ),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Expanded windows have no household hub: household settings
              // open from here (UX-DR127, "Household & members").
              if (windowClassOf(context) == WindowClass.expanded)
                const HubLinkRow(destination: AppDestination.householdSettings),
              MembersSectionHeading(l10n.membersHeading),
              ...switch (members) {
                AsyncValue(hasError: true) => [
                  MembersSentence(l10n.membersLoadFailed),
                ],
                AsyncValue(:final value?) => [
                  for (final member in value)
                    _MemberRow(
                      member: member,
                      isYou: member.uid == uid,
                      opensDetail: canManage && member.uid != uid,
                    ),
                ],
                _ => [const MembersProgress()],
              },
              if (canManage) ...[
                MembersSectionHeading(l10n.pendingInvitesHeading),
                const _PendingInvites(),
              ],
              if (members case AsyncData(value: final list))
                LeaveHouseholdSection(members: list, uid: uid),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Rời Hộ" at the end of S21, as [leaveOptionOf] the user's role in the
/// household shown and the number of active [members] says:
///
/// - [LeaveOption.leave]: "Rời Hộ" (in `error`) asks first: the user can
///   no longer read or write the book, their transactions stay, their
///   private funds here are deleted for good (nobody can see or restore
///   them, the user included), so export to a file first. While N changes
///   of this household wait to sync, it also says they will be dropped, and
///   its button is "Bỏ thay đổi và rời Hộ". "Rời Hộ" then calls
///   [HouseholdExitController.leave]: while it runs the button is
///   off with a progress ring; done, the app clears the device and opens
///   another household or S3. With no connection the snackbar says "Cần
///   mạng để rời Hộ" with "Thử lại"; any other failure shows its message.
/// - [LeaveOption.transferFirst] (the owner, with others): "Rời Hộ" opens
///   "Chọn Chủ hộ mới" ([LeaveOwnerSheet]), which leads to S22 of the
///   member chosen.
/// - [LeaveOption.deleteHousehold] (the owner alone): "Rời Hộ" opens the
///   "Xoá Hộ" flow ([showDeleteHouseholdFlow]), whose first step says that
///   leaving is deleting.
///
/// The owner also gets "Xoá Hộ" (`delete-household`, in `error`, Story
/// 5.3), which opens the same flow. While a leave or a deletion runs both
/// buttons are off, the one at work with a progress ring.
class LeaveHouseholdSection extends ConsumerWidget {
  /// Creates the section for the active [members] of the household shown,
  /// the user being [uid].
  const new({super.key, required this.members, required this.uid});

  /// The active members of the household shown.
  final List<HouseholdMember> members;

  /// The signed-in user's uid.
  final String? uid;

  Future<void> _leave(
    BuildContext context,
    WidgetRef ref,
    CurrentHousehold household,
  ) async {
    final l10n = AppLocalizations.of(context);
    // Read before any await: the controller is kept alive, so "Thử lại"
    // still works after S21 is gone; this widget's ref would not.
    final controller = ref.read(householdExitControllerProvider.notifier);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Consumer(
        builder: (dialogContext, ref, _) {
          final waiting = ref.watch(
            pendingChangesProvider.select(
              (changes) => changes.value?.of(household.id) ?? 0,
            ),
          );
          // Refused changes of this household go too (Story 3.12).
          final refused = ref.watch(
            syncIssuesProvider.select(
              (issues) => issues.value?.lostIfDropped(household.id) ?? 0,
            ),
          );
          return ConfirmDialog(
            title: l10n.leaveHouseholdTitle(household.name),
            body: [
              l10n.leaveHouseholdBody,
              if (waiting > 0) l10n.leaveHouseholdPendingBody(waiting),
              if (refused > 0) l10n.householdExitRejectedBody(refused),
            ].join('\n\n'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.commonCancel),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: dialogContext.appColors.error,
                ),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(
                  waiting > 0 || refused > 0
                      ? l10n.leaveHouseholdDiscardAndLeave
                      : l10n.leaveHouseholdAction,
                ),
              ),
            ],
          );
        },
      ),
    );
    if (!(confirmed ?? false) || !context.mounted) return;
    await _send(ScaffoldMessenger.of(context), controller, household.id);
  }

  static Future<void> _send(
    ScaffoldMessengerState messenger,
    HouseholdExitController controller,
    String householdId,
  ) async {
    final result = await controller.leave(householdId);
    if (result == null || !messenger.mounted) return;
    // In the language shown by then; the messenger outlives S21.
    final strings = AppLocalizations.of(messenger.context);
    final (message, retry) = switch (result) {
      // The device is being cleared; nothing to say here.
      Ok() => (null, false),
      Err(error: NetworkRequiredFailure()) => (
        strings.leaveHouseholdNetworkRequired,
        true,
      ),
      Err(:final error) => (failureMessage(strings, error), false),
    };
    if (message == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: retry
              ? SnackBarAction(
                  label: strings.authTryAgain,
                  onPressed: () =>
                      unawaited(_send(messenger, controller, householdId)),
                )
              : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final household = shownHouseholdOf(ref.watch(currentHouseholdProvider));
    if (household == null) return const SizedBox.shrink();
    final option = leaveOptionOf(household.role, members.length);
    final busy = ref.watch(
      householdExitControllerProvider.select(
        (state) =>
            state.phase == HouseholdExitPhase.leaving ? state.reason : null,
      ),
    );
    final style = OutlinedButton.styleFrom(
      foregroundColor: context.appColors.error,
    );
    const progress = SizedBox.square(
      dimension: leaveProgressSize,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
    void delete({bool fromLeave = false}) => unawaited(
      showDeleteHouseholdFlow(
        context,
        ref,
        household: household,
        activeMemberCount: members.length,
        fromLeave: fromLeave,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.spaceSm,
        right: AppSpacing.spaceSm,
        top: AppSpacing.spaceLg,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('leave-household'),
              style: style,
              onPressed: busy != null
                  ? null
                  : () => switch (option) {
                      LeaveOption.leave => unawaited(
                        _leave(context, ref, household),
                      ),
                      LeaveOption.transferFirst => unawaited(
                        showLeaveOwnerSheet(
                          context,
                          members: [
                            for (final member in members)
                              if (member.uid != uid) member,
                          ],
                        ),
                      ),
                      LeaveOption.deleteHousehold => delete(fromLeave: true),
                    },
              icon: busy == HouseholdExitReason.ended
                  ? progress
                  : const Icon(Symbols.logout_rounded),
              label: Text(l10n.leaveHouseholdAction),
            ),
            if (household.role == HouseholdRole.owner)
              OutlinedButton.icon(
                key: const ValueKey('delete-household'),
                style: style,
                onPressed: busy != null ? null : delete,
                icon: busy == HouseholdExitReason.deleted
                    ? progress
                    : const Icon(Symbols.delete_forever_rounded),
                label: Text(l10n.deleteHouseholdAction),
              ),
          ],
        ),
      ),
    );
  }
}

/// Size of the progress ring of "Rời Hộ" while `leaveHousehold` runs.
const double leaveProgressSize = 18;

/// Opens the [LeaveOwnerSheet] for [members] over the whole app as a
/// DESIGN `bottom-sheet`.
Future<void> showLeaveOwnerSheet(
  BuildContext context, {
  required List<HouseholdMember> members,
}) => showAppModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => LeaveOwnerSheet(members: members),
);

/// "Chọn Chủ hộ mới", for the owner who wants to leave while others are in
/// the household: ownership must move first. Lists the other [members];
/// tapping one closes the sheet and opens their S22, where "Chuyển quyền
/// Chủ hộ" is.
class LeaveOwnerSheet extends StatelessWidget {
  /// Creates the sheet of the other active [members].
  const new({super.key, required this.members});

  /// The active members other than the user.
  final List<HouseholdMember> members;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.margin,
          0,
          AppSpacing.margin,
          AppSpacing.spaceLg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.leaveOwnerTitle,
                      style: AppTypography.headlineSm.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.commonClose),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.leaveOwnerBody,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    for (final member in members)
                      MergeSemantics(
                        child: Semantics(
                          button: true,
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              onTap: () {
                                final router = GoRouter.of(context);
                                Navigator.of(context).pop();
                                router.go(AppRoutes.memberDetail(member.uid));
                              },
                              borderRadius: radius,
                              child: TwoLineRow(
                                leading: ExcludeSemantics(
                                  child: Icon(
                                    Symbols.person_rounded,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                title: memberLabel(l10n, member, isYou: false),
                                subtitle: roleLabel(l10n, member.role),
                                trailing: ExcludeSemantics(
                                  child: Icon(
                                    Symbols.chevron_right_rounded,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A section heading of S21 and S22 (`headline-sm`), with [trailing] at
/// the end when given.
class MembersSectionHeading extends StatelessWidget {
  /// Creates the heading [text].
  const new(this.text, {super.key, this.trailing});

  /// The heading.
  final String text;

  /// A widget after the heading, such as a progress ring.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      left: AppSpacing.spaceSm,
      right: AppSpacing.spaceSm,
      top: AppSpacing.spaceLg,
      bottom: AppSpacing.spaceXs,
    ),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: AppTypography.headlineSm.copyWith(
                color: context.appColors.onSurface,
              ),
            ),
          ),
        ),
        if (trailing case final trailing?) ...[
          const SizedBox(width: AppSpacing.spaceSm),
          trailing,
        ],
      ],
    ),
  );
}

/// A sentence in place of a list on S21 and S22 (`body-md`,
/// `on-surface-variant`).
class MembersSentence extends StatelessWidget {
  /// Creates the sentence [text].
  const new(this.text, {super.key});

  /// The sentence.
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.spaceSm),
    child: Text(
      text,
      style: AppTypography.bodyMd.copyWith(
        color: context.appColors.onSurfaceVariant,
      ),
    ),
  );
}

/// A progress ring in place of a list on S21 and S22.
class MembersProgress extends StatelessWidget {
  /// Creates the ring.
  const new({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(AppSpacing.spaceMd),
    child: Center(child: CircularProgressIndicator()),
  );
}

/// A row of S21 and S22 of two lines: [title] (`body-lg`) over [subtitle]
/// (`body-md`), with [leading] in front and [trailing] at the end, at
/// least [membersRowMinHeight] tall.
class TwoLineRow extends StatelessWidget {
  /// Creates the row.
  const new({
    super.key,
    required this.title,
    required this.subtitle,
    this.leading,
    this.trailing,
  });

  /// The first line.
  final String title;

  /// The second line.
  final String subtitle;

  /// A widget in front, such as an icon.
  final Widget? leading;

  /// A widget at the end, such as a chevron or a button.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final leading = this.leading;
    final trailing = this.trailing;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: membersRowMinHeight),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceSm),
        child: Row(
          children: [
            if (leading != null) ...[
              leading,
              const SizedBox(width: AppSpacing.spaceMd),
            ],
            Expanded(
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.bodyLg.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.spaceSm),
              trailing,
            ],
          ],
        ),
      ),
    );
  }
}

/// One member: their name (with "(Bạn)" for the user) over their role.
/// When it [opensDetail], it is a button with a chevron that opens S22.
class _MemberRow extends StatelessWidget {
  const new({
    required this.member,
    required this.isYou,
    required this.opensDetail,
  });

  final HouseholdMember member;
  final bool isYou;
  final bool opensDetail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final row = TwoLineRow(
      leading: ExcludeSemantics(
        child: Icon(Symbols.person_rounded, color: colors.onSurfaceVariant),
      ),
      title: memberLabel(l10n, member, isYou: isYou),
      subtitle: roleLabel(l10n, member.role),
      trailing: opensDetail
          ? ExcludeSemantics(
              child: Icon(
                Symbols.chevron_right_rounded,
                color: colors.onSurfaceVariant,
              ),
            )
          : null,
    );
    if (!opensDetail) return row;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: FocusRing(
            borderRadius: radius,
            child: InkWell(
              onTap: () => context.go(AppRoutes.memberDetail(member.uid)),
              borderRadius: radius,
              child: row,
            ),
          ),
        ),
      ),
    );
  }
}

/// The owner's pending invites, or "Chưa có Lời mời nào đang chờ".
class _PendingInvites extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final invites = ref.watch(pendingInvitesProvider);
    final now = ref.watch(appClockProvider)();
    return switch (invites) {
      AsyncValue(hasError: true) => MembersSentence(
        l10n.pendingInvitesLoadFailed,
      ),
      AsyncValue(value: final list?) when list.isEmpty => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MembersSentence(l10n.pendingInvitesEmpty),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.spaceSm,
              vertical: AppSpacing.spaceSm,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                key: const ValueKey('invites-empty-create'),
                onPressed: () => unawaited(showInviteSheet(context)),
                icon: const Icon(Symbols.person_add_alt_rounded),
                label: Text(l10n.inviteCreateAction),
              ),
            ),
          ),
        ],
      ),
      AsyncValue(value: final list?) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final invite in list)
            if (invite.expiresAt case final expires?)
              _InviteRow(
                invite: invite,
                remaining: InviteRemaining.of(expires, now),
              ),
        ],
      ),
      _ => const MembersProgress(),
    };
  }
}

/// One pending invite: its role over the time left, and "Thu hồi".
class _InviteRow extends ConsumerWidget {
  const new({required this.invite, required this.remaining});

  final Invite invite;
  final InviteRemaining remaining;

  Future<void> _revoke(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final householdId = ref.read(managedHouseholdIdProvider);
    final revoke = ref.read(revokeInviteProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ConfirmDialog(
        title: l10n.inviteRevokeTitle,
        body: l10n.inviteRevokeBody,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.inviteRevokeAction),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || householdId == null) return;
    final result = await revoke(householdId: householdId, inviteId: invite.id);
    if (!messenger.mounted) return;
    // In the language shown by then; the messenger outlives S21.
    final strings = AppLocalizations.of(messenger.context);
    final message = switch (result) {
      Ok(value: WriteAck.confirmed) => strings.inviteRevoked,
      Ok(value: WriteAck.queued) => strings.inviteRevokeQueued,
      Err(:final error) => failureMessage(strings, error),
    };
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return TwoLineRow(
      leading: ExcludeSemantics(
        child: Icon(
          Symbols.mail_rounded,
          color: context.appColors.onSurfaceVariant,
        ),
      ),
      title: roleLabel(l10n, invite.role),
      subtitle: inviteRemainingLabel(l10n, remaining),
      trailing: TextButton(
        onPressed: () => unawaited(_revoke(context, ref)),
        child: Text(l10n.inviteRevokeAction),
      ),
    );
  }
}

/// Opens the [InviteSheet] over the whole app as a DESIGN `bottom-sheet`.
Future<void> showInviteSheet(BuildContext context) =>
    showAppModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const InviteSheet(),
    );

/// The sheet that makes an invite (FR-4), in three steps:
///
/// 1. the role: Người ghi ("Xem sổ và ghi Giao dịch") or Người xem ("Chỉ
///    xem sổ");
/// 2. "Đang tạo Lời mời…" while the server confirms ([InviteController]);
///    offline after [inviteAckTimeout], "Cần mạng để tạo Lời mời" and
///    "Thử lại", other failures their message;
/// 3. the invite: the link (when there is a web address,
///    [inviteLinkOriginProvider]), the code in groups, "Dùng một lần, hết
///    hạn sau 7 ngày", and "Chia sẻ", "Sao chép", "Xong". The system share
///    sheet opens by itself once ([textSharerProvider]); when "Chia sẻ"
///    cannot open it, a line says so and "Sao chép" puts the same text on
///    the clipboard. A failed automatic share says nothing.
///
/// The sheet closes by itself when the user can no longer manage members.
class InviteSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key});

  @override
  ConsumerState<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<InviteSheet> {
  /// The line under the buttons after sharing or copying, or `null`.
  String? _notice;

  String? _messageFor(CreatedInvite invite) {
    final household = ref.read(currentHouseholdProvider).value;
    if (household == null) return null;
    return inviteShareMessage(
      AppLocalizations.of(context),
      householdName: household.name,
      invite: invite,
      origin: ref.read(inviteLinkOriginProvider),
    );
  }

  /// Opens the share sheet with the invite text. Only a share the user
  /// [tapped] that fails says so: on web the automatic share runs after
  /// the server answered, outside the tap that allows Web Share, and
  /// usually fails where "Chia sẻ" works.
  Future<void> _share(CreatedInvite invite, {required bool tapped}) async {
    final message = _messageFor(invite);
    if (message == null) return;
    final opened = await ref.read(textSharerProvider)(message);
    if (!mounted || (!opened && !tapped)) return;
    setState(
      () => _notice = opened
          ? null
          : AppLocalizations.of(context).inviteShareFailed,
    );
  }

  Future<void> _copy(CreatedInvite invite) async {
    final message = _messageFor(invite);
    if (message == null) return;
    await Clipboard.setData(ClipboardData(text: message));
    if (!mounted) return;
    setState(() => _notice = AppLocalizations.of(context).inviteCopied);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final state = ref.watch(inviteControllerProvider);
    final controller = ref.read(inviteControllerProvider.notifier);
    ref
      ..listen(inviteControllerProvider, (previous, next) {
        final created = next.created;
        if (previous?.created == null && created != null) {
          unawaited(_share(created, tapped: false));
        }
      })
      ..listen(managedHouseholdIdProvider, (_, householdId) {
        if (householdId == null && mounted) Navigator.of(context).pop();
      });
    final created = state.created;
    final title = created != null
        ? l10n.inviteCreatedTitle(roleLabel(l10n, created.role))
        : l10n.inviteRoleTitle;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.margin,
          0,
          AppSpacing.margin,
          AppSpacing.spaceLg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: AppTypography.headlineSm.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                if (created == null)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.commonClose),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Flexible(
              child: SingleChildScrollView(
                child: switch (state) {
                  InviteFlowState(created: final invite?) => _InviteResult(
                    invite: invite,
                    notice: _notice,
                    onShare: () => unawaited(_share(invite, tapped: true)),
                    onCopy: () => unawaited(_copy(invite)),
                  ),
                  InviteFlowState(busy: true) => _Creating(l10n.inviteCreating),
                  InviteFlowState(failure: final error?) => _InviteFailure(
                    failure: error,
                    onRetry: () => unawaited(controller.retry()),
                  ),
                  _ => _RoleChoice(
                    onChosen: (role) => unawaited(controller.create(role)),
                  ),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The two roles an invite can give, each with what it allows.
class _RoleChoice extends StatelessWidget {
  const new({required this.onChosen});

  final ValueChanged<HouseholdRole> onChosen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (role, description) in [
          (HouseholdRole.editor, l10n.inviteRoleEditorDescription),
          (HouseholdRole.viewer, l10n.inviteRoleViewerDescription),
        ])
          MergeSemantics(
            child: Semantics(
              button: true,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: () => onChosen(role),
                  borderRadius: radius,
                  child: TwoLineRow(
                    title: roleLabel(l10n, role),
                    subtitle: description,
                    trailing: Icon(
                      Symbols.chevron_right_rounded,
                      color: context.appColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A progress ring with [text].
class _Creating extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceMd),
    child: Row(
      children: [
        const SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 3),
        ),
        const SizedBox(width: AppSpacing.spaceMd),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              text,
              style: AppTypography.bodyMd.copyWith(
                color: context.appColors.onSurface,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Why the invite could not be made, as a DESIGN `field-error`, with
/// "Thử lại" ([onRetry]) when the device is offline. Announced to screen
/// readers when it appears.
class _InviteFailure extends StatelessWidget {
  const new({required this.failure, required this.onRetry});

  final Failure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final offline = failure is NetworkRequiredFailure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: FieldError(
            message: offline
                ? l10n.inviteNetworkRequired
                : failureMessage(l10n, failure),
          ),
        ),
        if (offline) ...[
          const SizedBox(height: AppSpacing.spaceXs),
          Wrap(
            children: [
              TextButton(onPressed: onRetry, child: Text(l10n.authTryAgain)),
            ],
          ),
        ],
      ],
    );
  }
}

/// The invite the server confirmed: link, code, its limits, and the three
/// buttons; [notice] says how the last share or copy went.
class _InviteResult extends ConsumerWidget {
  const new({
    required this.invite,
    required this.notice,
    required this.onShare,
    required this.onCopy,
  });

  final CreatedInvite invite;
  final String? notice;
  final VoidCallback onShare;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final origin = ref.watch(inviteLinkOriginProvider);
    final labelStyle = AppTypography.labelMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    final notice = this.notice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (origin != null) ...[
          Text(l10n.inviteLinkLabel, style: labelStyle),
          const SizedBox(height: AppSpacing.spaceXs),
          SelectableText(
            inviteLink(origin, invite.code).toString(),
            style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
        ],
        Text(l10n.inviteCodeLabel, style: labelStyle),
        const SizedBox(height: AppSpacing.spaceXs),
        SelectableText(
          formatInviteCode(invite.code),
          style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Text(
          l10n.inviteSingleUse(inviteLifetime.inDays),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          overflowAlignment: OverflowBarAlignment.end,
          spacing: AppSpacing.spaceSm,
          overflowSpacing: AppSpacing.spaceXs,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.inviteDoneAction),
            ),
            OutlinedButton.icon(
              onPressed: onCopy,
              icon: const Icon(Symbols.content_copy_rounded),
              label: Text(l10n.inviteCopyAction),
            ),
            FilledButton.icon(
              onPressed: onShare,
              icon: const Icon(Symbols.share_rounded),
              label: Text(l10n.inviteShareAction),
            ),
          ],
        ),
        if (notice != null) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          Semantics(
            liveRegion: true,
            child: Text(
              notice,
              style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
            ),
          ),
        ],
      ],
    );
  }
}
