import 'dart:async';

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
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/household/members_providers.dart';
import 'package:our_money/presentation/household/members_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the progress ring of S22 while an action is on its way.
const double memberActionProgressSize = 24;

/// S22 (FR-6), "Chi tiết Thành viên", below S21 at
/// `/household/members/<uid>`: a [DestinationPage] of
/// [AppDestination.householdMembers] (the sidebar keeps "Household &
/// members" selected) titled "Chi tiết Thành viên", with a back button on
/// compact and medium windows and as the page heading on expanded ones.
class MemberDetailScreen extends StatelessWidget {
  /// Creates S22 for member [memberUid].
  const new({super.key, required this.memberUid});

  /// The uid of the member shown.
  final String memberUid;

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: AppDestination.householdMembers,
    title: AppLocalizations.of(context).memberDetailTitle,
    body: (context, padding) =>
        MemberDetailBody(memberUid: memberUid, padding: padding),
  );
}

/// The content of S22 for member [memberUid]:
///
/// - their name ([memberLabel]) and role at the top; a progress ring while
///   the members load, `membersLoadFailed` when they cannot be read, and
///   "Thành viên này không còn trong Hộ" when [memberUid] is not an active
///   member ([activeMemberProvider]);
/// - only while the user may change this member ([canManageMemberProvider]:
///   the owner, on another member who is not the owner), the actions:
///   - "Vai trò": Người ghi and Người xem with what each may do, the
///     current one checked (`selected` for screen readers). The other one
///     asks first ([ConfirmDialog] with what changes), then "Đổi Vai trò"
///     calls `changeRole`; done, the snackbar "Đã đổi Vai trò thành …";
///   - "Chuyển quyền Chủ hộ": asks first (they become the owner, the user
///     an editor who no longer manages; only the owner can give it back),
///     then "Chuyển quyền" calls `transferOwnership`; done, no snackbar of
///     its own (the app-wide role snackbar says it);
///   - "Xoá khỏi Hộ" (in `error`, the DESIGN `destructiveForeground`):
///     asks first (they can no longer read or write the book, their
///     transactions stay with their name, their private funds are deleted
///     for good), then "Xoá khỏi Hộ" calls `removeMember`; done, the
///     snackbar "Đã xoá {name} khỏi Hộ" and back to S21.
///
/// While an action is on its way ([MemberActionController]) every button
/// is off and a progress ring shows. With no connection the snackbar says
/// "Cần mạng để …" with "Thử lại", which sends the same action again; any
/// other failure shows its message. The actions go as soon as the user
/// may no longer change the member, and an open dialog closes.
class MemberDetailBody extends ConsumerStatefulWidget {
  /// Creates the content for member [memberUid], keeping [padding] clear of
  /// the bars.
  const new({
    super.key,
    required this.memberUid,
    this.padding = EdgeInsets.zero,
  });

  /// The uid of the member shown.
  final String memberUid;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  ConsumerState<MemberDetailBody> createState() => _MemberDetailBodyState();
}

class _MemberDetailBodyState extends ConsumerState<MemberDetailBody> {
  String get _uid => widget.memberUid;

  /// Asks with [title], [body] and the confirm button [action] (in `error`
  /// when [destructive]); `true` once confirmed. The dialog closes by
  /// itself, unconfirmed, when the user may no longer change the member.
  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
    bool destructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _MemberActionDialog(
        memberUid: _uid,
        title: title,
        body: body,
        action: action,
        destructive: destructive,
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _changeRole(HouseholdMember member, HouseholdRole role) async {
    final l10n = AppLocalizations.of(context);
    final name = memberLabel(l10n, member, isYou: false);
    final confirmed = await _confirm(
      title: l10n.changeRoleTitle(roleLabel(l10n, role)),
      body: role == HouseholdRole.viewer
          ? l10n.changeRoleToViewerBody(name)
          : l10n.changeRoleToEditorBody(name),
      action: l10n.changeRoleAction,
    );
    if (confirmed && mounted) await _sendChangeRole(role);
  }

  Future<void> _sendChangeRole(HouseholdRole role) async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final result = await ref
        .read(memberActionControllerProvider(_uid).notifier)
        .changeRole(role);
    if (result == null || !messenger.mounted) return;
    // In the language shown by then; the messenger outlives S22.
    final strings = AppLocalizations.of(messenger.context);
    switch (result) {
      case Ok():
        _show(messenger, strings.roleChanged(roleLabel(strings, role)));
      case Err(error: NetworkRequiredFailure()):
        _show(
          messenger,
          strings.changeRoleNetworkRequired,
          retry: () => unawaited(_sendChangeRole(role)),
        );
      case Err(:final error):
        _show(messenger, failureMessage(strings, error));
    }
  }

  Future<void> _transfer(HouseholdMember member) async {
    final l10n = AppLocalizations.of(context);
    final name = memberLabel(l10n, member, isYou: false);
    final confirmed = await _confirm(
      title: l10n.transferOwnershipTitle(name),
      body: l10n.transferOwnershipBody(
        name,
        roleLabel(l10n, HouseholdRole.editor),
      ),
      action: l10n.transferOwnershipConfirm,
    );
    if (confirmed && mounted) await _sendTransfer();
  }

  Future<void> _sendTransfer() async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final result = await ref
        .read(memberActionControllerProvider(_uid).notifier)
        .transferOwnership();
    if (result == null || !messenger.mounted) return;
    final strings = AppLocalizations.of(messenger.context);
    switch (result) {
      case Ok():
        // The app-wide "Vai trò của bạn giờ là Người ghi" says it once the
        // new role arrives.
        break;
      case Err(error: NetworkRequiredFailure()):
        _show(
          messenger,
          strings.transferOwnershipNetworkRequired,
          retry: () => unawaited(_sendTransfer()),
        );
      case Err(:final error):
        _show(messenger, failureMessage(strings, error));
    }
  }

  Future<void> _remove(HouseholdMember member) async {
    final l10n = AppLocalizations.of(context);
    final name = memberLabel(l10n, member, isYou: false);
    final confirmed = await _confirm(
      title: l10n.memberRemoveTitle(name),
      body: l10n.memberRemoveBody(name),
      action: l10n.memberRemoveAction,
      destructive: true,
    );
    if (confirmed && mounted) await _sendRemove(member);
  }

  Future<void> _sendRemove(HouseholdMember member) async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final result = await ref
        .read(memberActionControllerProvider(_uid).notifier)
        .removeMember();
    if (result == null || !messenger.mounted) return;
    final strings = AppLocalizations.of(messenger.context);
    switch (result) {
      case Ok():
        _show(
          messenger,
          strings.memberRemoved(memberLabel(strings, member, isYou: false)),
        );
        // S22 of a member who is gone says only that: back to the list.
        if (mounted) router.go(AppRoutes.householdMembers);
      case Err(error: NetworkRequiredFailure()):
        _show(
          messenger,
          strings.memberRemoveNetworkRequired,
          retry: () => unawaited(_sendRemove(member)),
        );
      case Err(:final error):
        _show(messenger, failureMessage(strings, error));
    }
  }

  void _show(
    ScaffoldMessengerState messenger,
    String message, {
    VoidCallback? retry,
  }) {
    final strings = AppLocalizations.of(messenger.context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: retry == null
              ? null
              : SnackBarAction(label: strings.authTryAgain, onPressed: retry),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final member = ref.watch(activeMemberProvider(_uid));
    final canManage = ref.watch(canManageMemberProvider(_uid));
    final busy = ref.watch(memberActionControllerProvider(_uid));
    final you = ref.watch(authStateProvider.select((a) => a.value?.uid));
    return SingleChildScrollView(
      padding: widget.padding.add(
        const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
      ),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: switch (member) {
              AsyncValue(hasError: true) => [
                MembersSentence(l10n.membersLoadFailed),
              ],
              AsyncValue(:final value?) => [
                _MemberHeader(member: value, isYou: value.uid == you),
                if (canManage) ...[
                  GroupedListSection(
                    title: l10n.memberDetailRoleHeading,
                    titleTrailing: busy
                        ? const SizedBox.square(
                            dimension: memberActionProgressSize,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : null,
                    rows: [
                      _RoleOptions(
                        current: value.role,
                        enabled: !busy,
                        onChosen: (role) => unawaited(_changeRole(value, role)),
                      ),
                    ],
                  ),
                  const SizedBox(height: GroupedListTokens.groupGap),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.spaceSm,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TonalButton.icon(
                        onPressed: busy
                            ? null
                            : () => unawaited(_transfer(value)),
                        icon: const Icon(Symbols.swap_horiz_rounded),
                        label: Text(l10n.transferOwnershipAction),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceSm),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.spaceSm,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: DangerTonalButton.icon(
                        onPressed: busy
                            ? null
                            : () => unawaited(_remove(value)),
                        icon: const Icon(Symbols.person_remove_rounded),
                        label: Text(l10n.memberRemoveAction),
                      ),
                    ),
                  ),
                ],
              ],
              AsyncValue(hasValue: true) => [
                MembersSentence(l10n.memberDetailGone),
              ],
              _ => [const MembersProgress()],
            },
          ),
        ),
      ),
    );
  }
}

/// The member's name (`headline-sm`, with "(Bạn)" for the user) over their
/// role (`body-md`).
class _MemberHeader extends StatelessWidget {
  const new({required this.member, required this.isYou});

  final HouseholdMember member;
  final bool isYou;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceSm),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(
              Symbols.person_rounded,
              size: 40,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.spaceMd),
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      memberLabel(l10n, member, isYou: isYou),
                      style: AppTypography.headlineSm.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  Text(
                    roleLabel(l10n, member.role),
                    style: AppTypography.bodyMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Người ghi and Người xem, each with what it may do; [current] is checked
/// and `selected`, the other a button that calls [onChosen] while
/// [enabled].
class _RoleOptions extends StatelessWidget {
  const new({
    required this.current,
    required this.enabled,
    required this.onChosen,
  });

  final HouseholdRole current;
  final bool enabled;
  final ValueChanged<HouseholdRole> onChosen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (role, description) in [
          (HouseholdRole.editor, l10n.inviteRoleEditorDescription),
          (HouseholdRole.viewer, l10n.inviteRoleViewerDescription),
        ])
          if (role == current)
            MergeSemantics(
              child: Semantics(
                selected: true,
                inMutuallyExclusiveGroup: true,
                child: TwoLineRow(
                  title: roleLabel(l10n, role),
                  subtitle: description,
                  trailing: ExcludeSemantics(
                    child: Icon(Symbols.check_rounded, color: colors.primary),
                  ),
                ),
              ),
            )
          else
            MergeSemantics(
              child: Semantics(
                button: true,
                selected: false,
                inMutuallyExclusiveGroup: true,
                enabled: enabled,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: enabled ? () => onChosen(role) : null,
                    borderRadius: radius,
                    child: TwoLineRow(
                      title: roleLabel(l10n, role),
                      subtitle: description,
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

/// The [ConfirmDialog] of an S22 action: [title], [body], "Huỷ" and
/// [action] (in `error` when [destructive]). Answers `true` on [action];
/// closes by itself, answering `false`, once the user may no longer change
/// member [memberUid].
class _MemberActionDialog extends ConsumerWidget {
  const new({
    required this.memberUid,
    required this.title,
    required this.body,
    required this.action,
    this.destructive = false,
  });

  final String memberUid;
  final String title;
  final String body;
  final String action;
  final bool destructive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    ref.listen(canManageMemberProvider(memberUid), (_, canManage) {
      if (!canManage && (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.of(context).pop(false);
      }
    });
    return ConfirmDialog(
      title: title,
      body: body,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          style: destructive
              ? TextButton.styleFrom(foregroundColor: context.appColors.error)
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(action),
        ),
      ],
    );
  }
}
