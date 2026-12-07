import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/account_deletion_controller.dart';
import 'package:our_money/presentation/auth/recent_sign_in_dialog.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The value of the "Tự động" choice of a new owner in step 1.
const String _automaticOwner = '';

/// S37, "Xoá tài khoản" (Story 5.4, FR-31, CR-1), from S34 › Tài khoản, or
/// from "Rút lại đồng ý xử lý dữ liệu" ([fromWithdraw]): two steps, then
/// [AccountDeletionController.deleteAccount].
///
/// 1. [DeleteAccountIntroDialog]: what is deleted, what is kept, the
///    households deleted with the account, and the new owner of each
///    household that needs one.
/// 2. [DeleteAccountFinalDialog]: the last confirmation, signing in again
///    first when the last sign-in is too old; it sends the Command.
///
/// Done, the device is cleared and the router goes to S1
/// ([SignOutController.finish]). With no connection the snackbar says "Cần
/// mạng để xoá tài khoản." with "Thử lại"; any other failure shows its
/// message.
Future<void> showDeleteAccountFlow(
  BuildContext context, {
  bool fromWithdraw = false,
}) async {
  // Read before any await: the controllers are kept alive, so "Thử lại"
  // still works after S34 is gone.
  final container = ProviderScope.containerOf(context, listen: false);
  final controller = container.read(accountDeletionControllerProvider.notifier);
  final signOut = container.read(signOutControllerProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  final newOwners = await showDialog<Map<String, String>>(
    context: context,
    builder: (_) => DeleteAccountIntroDialog(fromWithdraw: fromWithdraw),
  );
  if (newOwners == null || !context.mounted) return;
  final result = await showDialog<Result<void, Failure>>(
    context: context,
    builder: (_) => DeleteAccountFinalDialog(newOwners: newOwners),
  );
  if (result == null) return;
  _report(messenger, controller, signOut, newOwners, result);
}

/// Sends `deleteAccount` again from "Thử lại", then reports the answer.
Future<void> _retry(
  ScaffoldMessengerState messenger,
  AccountDeletionController controller,
  SignOutController signOut,
  Map<String, String> newOwners,
) async {
  final result = await controller.deleteAccount(newOwners);
  if (result == null) return;
  _report(messenger, controller, signOut, newOwners, result);
}

/// Goes to S1 after a success; otherwise shows the failure of [result] on
/// S34: "Cần mạng để xoá tài khoản." with "Thử lại", or the failure's
/// message.
void _report(
  ScaffoldMessengerState messenger,
  AccountDeletionController controller,
  SignOutController signOut,
  Map<String, String> newOwners,
  Result<void, Failure> result,
) {
  if (result is Ok) {
    // The device is cleared: let the router go to S1.
    signOut.finish();
    return;
  }
  if (!messenger.mounted) return;
  // In the language shown by then; the messenger outlives S34.
  final strings = AppLocalizations.of(messenger.context);
  final (message, retry) = switch (result) {
    Err(error: NetworkRequiredFailure()) => (
      strings.deleteUserAccountNetworkRequired,
      true,
    ),
    Err(:final error) => (failureMessage(strings, error), false),
    Ok() => (null, false),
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
                onPressed: () => unawaited(
                  _retry(messenger, controller, signOut, newOwners),
                ),
              )
            : null,
      ),
    );
}

/// The number of changes on this device that deleting the account drops,
/// in every household: waiting to sync, and refused but kept (Story 3.12).
({int waiting, int refused}) _droppedChanges(WidgetRef ref) => (
  waiting: ref.watch(
    pendingChangesProvider.select((changes) => changes.value?.total ?? 0),
  ),
  refused: ref.watch(
    syncIssuesProvider.select((issues) => issues.value?.lostIfDropped() ?? 0),
  ),
);

/// Step 1 of "Xoá tài khoản" (`delete-account-step-1`), which scrolls:
/// opened from withdrawing consent ([fromWithdraw]) it first says that
/// withdrawing consent to data processing means deleting the account; then
/// what is deleted (the sign-in account, the settings, the note
/// suggestions, the private funds in every household, and the households
/// where the user is alone, by name, with all their data), what is kept
/// (the transactions recorded in households others stay in, shown as
/// "Thành viên cũ"; the consent records and the action log, without
/// amounts or notes, as the privacy policy says), that nothing can be
/// restored, that server backups keep it at most 14 more days, and to
/// export first. While changes on this device wait or were refused, it
/// says how many go.
///
/// Each household the user owns with others gets a choice of its new owner
/// (`delete-account-owner-{hid}`), "Tự động" by default, with the rule of
/// the automatic choice under it.
///
/// While the members of the households load, it says so and "Tiếp tục" is
/// off. "Huỷ" (focused first) pops `null`; "Tiếp tục" pops the chosen
/// owners by household ID ("Tự động" left out).
class DeleteAccountIntroDialog extends ConsumerStatefulWidget {
  /// Creates step 1.
  const new({super.key, this.fromWithdraw = false});

  /// Whether it was opened from withdrawing consent to data processing.
  final bool fromWithdraw;

  @override
  ConsumerState<DeleteAccountIntroDialog> createState() =>
      _DeleteAccountIntroDialogState();
}

class _DeleteAccountIntroDialogState
    extends ConsumerState<DeleteAccountIntroDialog> {
  /// The owner chosen per household ID; missing for "Tự động".
  final Map<String, String> _owners = {};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final preview = ref.watch(accountDeletionPreviewProvider);
    final (:waiting, :refused) = _droppedChanges(ref);
    String nameOf(String householdId) =>
        preview?.names[householdId] ?? l10n.deleteUserAccountHouseholdUnnamed;
    final deleted = preview?.plan.deletedHouseholdIds ?? const <String>[];
    final ownerChanges = preview?.plan.ownerChanges ?? const [];
    return ConfirmDialog(
      key: const ValueKey('delete-account-step-1'),
      title: l10n.deleteUserAccountTitle,
      body: [
        if (widget.fromWithdraw) l10n.deleteUserAccountFromWithdrawBody,
        l10n.deleteUserAccountDeletedBody,
        if (deleted.isNotEmpty)
          l10n.deleteUserAccountHouseholdsBody(
            deleted.length,
            deleted.map(nameOf).join(', '),
          ),
        l10n.deleteUserAccountKeptBody,
        l10n.deleteHouseholdKeepBody,
        if (waiting > 0) l10n.deleteUserAccountPendingBody(waiting),
        if (refused > 0) l10n.householdExitRejectedBody(refused),
      ].join('\n\n'),
      status: preview == null
          ? Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  Expanded(
                    child: Text(
                      l10n.deleteUserAccountLoading,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : ownerChanges.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final change in ownerChanges) ...[
                  _OwnerChoice(
                    key: ValueKey('delete-account-owner-${change.householdId}'),
                    label: l10n.deleteUserAccountOwnerLabel(
                      nameOf(change.householdId),
                    ),
                    candidates: change.candidates,
                    value: _owners[change.householdId] ?? _automaticOwner,
                    onChanged: (uid) => setState(() {
                      if (uid == null || uid == _automaticOwner) {
                        _owners.remove(change.householdId);
                      } else {
                        _owners[change.householdId] = uid;
                      }
                    }),
                  ),
                  const SizedBox(height: AppSpacing.spaceSm),
                ],
                Text(
                  l10n.deleteUserAccountOwnerRule,
                  style: AppTypography.bodySm.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: const ValueKey('delete-account-continue'),
          onPressed: preview == null
              ? null
              : () => Navigator.of(context).pop({
                  // Only owners still offered: the members may have changed.
                  for (final change in ownerChanges)
                    if (_owners[change.householdId] case final uid?
                        when change.candidates.any((m) => m.uid == uid))
                      change.householdId: uid,
                }),
          child: Text(l10n.deleteHouseholdContinue),
        ),
      ],
    );
  }
}

/// The choice of the new owner of one household: "Tự động" or one of the
/// [candidates], by name and role.
class _OwnerChoice extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.candidates,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<HouseholdMember> candidates;
  final String value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = AppTypography.bodyLg.copyWith(
      color: context.appColors.onSurface,
    );
    // A chosen member who left is no longer offered: back to "Tự động".
    final shown = candidates.any((member) => member.uid == value)
        ? value
        : _automaticOwner;
    return DropdownButtonFormField<String>(
      icon: const Icon(Symbols.chevron_right_rounded),
      initialValue: shown,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        DropdownMenuItem(
          value: _automaticOwner,
          child: Text(l10n.deleteUserAccountOwnerAuto, style: style),
        ),
        for (final member in candidates)
          DropdownMenuItem(
            value: member.uid,
            child: Text(
              l10n.deleteUserAccountOwnerOption(
                member.displayName ?? l10n.membersUnnamed,
                roleLabel(l10n, member.role),
              ),
              style: style,
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// Step 2 of "Xoá tài khoản": "Xoá hẳn tài khoản?" and that this is the
/// last step, a [RecentSignInConfirmDialog] (keys `delete-account-…`).
///
/// It asks to sign in again ("Vì an toàn, hãy đăng nhập lại để xoá tài
/// khoản") when the last sign-in is older than [recentSignInLimit].
/// Otherwise the button is "Xoá tài khoản", or "Bỏ thay đổi và xoá tài
/// khoản" while changes on this device would be dropped. The button sends
/// [AccountDeletionController.deleteAccount] with [newOwners] and stays
/// off with a progress ring while it runs and the device is cleared; the
/// answer pops the dialog with it.
class DeleteAccountFinalDialog extends ConsumerWidget {
  /// Creates step 2 with the owners chosen in step 1.
  const new({super.key, required this.newOwners});

  /// The new owner chosen per household ID.
  final Map<String, String> newOwners;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (:waiting, :refused) = _droppedChanges(ref);
    final deleting = ref.watch(
      accountDeletionControllerProvider.select(
        (phase) => phase != AccountDeletionPhase.idle,
      ),
    );
    return RecentSignInConfirmDialog(
      keyPrefix: 'delete-account',
      title: l10n.deleteUserAccountFinalTitle,
      body: l10n.deleteUserAccountFinalBody,
      reauthBody: l10n.deleteUserAccountReauthBody,
      confirmLabel: waiting > 0 || refused > 0
          ? l10n.deleteUserAccountDiscardAndDelete
          : l10n.deleteUserAccountAction,
      busy: deleting,
      send: () => ref
          .read(accountDeletionControllerProvider.notifier)
          .deleteAccount(newOwners),
    );
  }
}
