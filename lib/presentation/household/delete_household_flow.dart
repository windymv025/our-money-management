import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/member_exit.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/recent_sign_in_dialog.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/household/household_exit_controller.dart';

/// How recent the last sign-in must be for step 2 of "Xoá Hộ" to delete
/// at once ([recentSignInLimit]); older, it asks to sign in again first.
const Duration deleteHouseholdSignInLimit = recentSignInLimit;

/// "Xoá Hộ" (Story 5.3, FR-31), for the owner at the end of S21, or for the
/// owner alone from "Rời Hộ" ([fromLeave]): two steps, then
/// [HouseholdExitController.deleteHousehold].
///
/// 1. [DeleteHouseholdIntroDialog]: what is deleted.
/// 2. [DeleteHouseholdFinalDialog]: the last confirmation, signing in again
///    first when the last sign-in is too old; it sends the Command.
///
/// Done, the app clears the device and opens another household or S3,
/// without the "đã bị xoá" notice. With no connection the snackbar says
/// "Cần mạng để xoá Hộ." with "Thử lại"; any other failure shows its
/// message.
Future<void> showDeleteHouseholdFlow(
  BuildContext context,
  WidgetRef ref, {
  required CurrentHousehold household,
  required int activeMemberCount,
  bool fromLeave = false,
}) async {
  // Read before any await: the controller is kept alive, so "Thử lại"
  // still works after S21 is gone; this widget's ref would not.
  final controller = ref.read(householdExitControllerProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  final goOn = await showDialog<bool>(
    context: context,
    builder: (_) => DeleteHouseholdIntroDialog(
      household: household,
      activeMemberCount: activeMemberCount,
      fromLeave: fromLeave,
    ),
  );
  if (!(goOn ?? false) || !context.mounted) return;
  final result = await showDialog<Result<void, Failure>>(
    context: context,
    builder: (_) => DeleteHouseholdFinalDialog(household: household),
  );
  if (result == null) return;
  _report(messenger, controller, household.id, result);
}

/// Sends `deleteHousehold` again from "Thử lại", then reports the answer.
Future<void> _retry(
  ScaffoldMessengerState messenger,
  HouseholdExitController controller,
  String householdId,
) async {
  final result = await controller.deleteHousehold(householdId);
  if (result == null) return;
  _report(messenger, controller, householdId, result);
}

/// Shows the failure of [result] on S21: "Cần mạng để xoá Hộ." with "Thử
/// lại", or the failure's message. Nothing for success: the device is
/// being cleared.
void _report(
  ScaffoldMessengerState messenger,
  HouseholdExitController controller,
  String householdId,
  Result<void, Failure> result,
) {
  if (!messenger.mounted) return;
  // In the language shown by then; the messenger outlives S21.
  final strings = AppLocalizations.of(messenger.context);
  final (message, retry) = switch (result) {
    Ok() => (null, false),
    Err(error: NetworkRequiredFailure()) => (
      strings.deleteHouseholdNetworkRequired,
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
                    unawaited(_retry(messenger, controller, householdId)),
              )
            : null,
      ),
    );
}

/// The number of changes of household [householdId] that deleting it
/// drops: waiting to sync, and refused but kept (Story 3.12).
({int waiting, int refused}) _droppedChanges(
  WidgetRef ref,
  String householdId,
) => (
  waiting: ref.watch(
    pendingChangesProvider.select(
      (changes) => changes.value?.of(householdId) ?? 0,
    ),
  ),
  refused: ref.watch(
    syncIssuesProvider.select(
      (issues) => issues.value?.lostIfDropped(householdId) ?? 0,
    ),
  ),
);

/// Step 1 of "Xoá Hộ": "Xoá Hộ {tên}?", the number of active members
/// ([activeMemberCount]), the transactions and accounts not deleted in the
/// ledger shown ([householdDataCountsOf]; without numbers while it loads),
/// the other data deleted, that nothing can be restored, that server
/// backups keep it at most 14 more days, and to export first. Opened from
/// "Rời Hộ" ([fromLeave]) it first says that leaving is deleting. While
/// changes of the household wait or were refused, it says how many go.
///
/// "Huỷ" (focused first) pops `false`; "Tiếp tục" pops `true`.
class DeleteHouseholdIntroDialog extends ConsumerWidget {
  /// Creates step 1 for [household].
  const new({
    super.key,
    required this.household,
    required this.activeMemberCount,
    this.fromLeave = false,
  });

  /// The household to delete.
  final CurrentHousehold household;

  /// The number of active members, the user included.
  final int activeMemberCount;

  /// Whether the owner alone opened it from "Rời Hộ".
  final bool fromLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Numbers only from a loaded ledger: while it loads, or when it failed
    // (the snapshot is then empty), the body says no number.
    final loaded = ref.watch(
      ledgerStateProvider.select((state) => state.value?.loaded ?? false),
    );
    final counts = loaded
        ? ref.watch(bookSnapshotProvider.select(householdDataCountsOf))
        : null;
    final (:waiting, :refused) = _droppedChanges(ref, household.id);
    return ConfirmDialog(
      key: const ValueKey('delete-household-step-1'),
      title: l10n.deleteHouseholdTitle(household.name),
      body: [
        if (fromLeave) l10n.deleteHouseholdOnlyMemberBody,
        l10n.deleteHouseholdMembersBody(activeMemberCount),
        if (counts == null)
          l10n.deleteHouseholdDataBodyUnknown
        else
          l10n.deleteHouseholdDataBody(
            l10n.deleteHouseholdTransactionCount(counts.transactions),
            l10n.deleteHouseholdAccountCount(counts.accounts),
          ),
        l10n.deleteHouseholdKeepBody,
        if (waiting > 0) l10n.deleteHouseholdPendingBody(waiting),
        if (refused > 0) l10n.householdExitRejectedBody(refused),
      ].join('\n\n'),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: const ValueKey('delete-household-continue'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.deleteHouseholdContinue),
        ),
      ],
    );
  }
}

/// Step 2 of "Xoá Hộ": "Xoá hẳn Hộ {tên}?" and that this is the last step,
/// a [RecentSignInConfirmDialog] (keys `delete-household-…`).
///
/// It asks to sign in again ("Vì an toàn, hãy đăng nhập lại để xoá Hộ")
/// when the last sign-in is older than [deleteHouseholdSignInLimit].
/// Otherwise the button is "Xoá Hộ", or "Bỏ thay đổi và xoá Hộ" while
/// changes of the household would be dropped. The button sends
/// [HouseholdExitController.deleteHousehold] and stays off with a progress
/// ring while it runs; the answer pops the dialog with it.
class DeleteHouseholdFinalDialog extends ConsumerWidget {
  /// Creates step 2 for [household].
  const new({super.key, required this.household});

  /// The household to delete.
  final CurrentHousehold household;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (:waiting, :refused) = _droppedChanges(ref, household.id);
    final exiting = ref.watch(
      householdExitControllerProvider.select(
        (state) => state.phase != HouseholdExitPhase.idle,
      ),
    );
    return RecentSignInConfirmDialog(
      keyPrefix: 'delete-household',
      title: l10n.deleteHouseholdFinalTitle(household.name),
      body: l10n.deleteHouseholdFinalBody,
      reauthBody: l10n.deleteHouseholdReauthBody,
      confirmLabel: waiting > 0 || refused > 0
          ? l10n.deleteHouseholdDiscardAndDelete
          : l10n.deleteHouseholdAction,
      busy: exiting,
      send: () => ref
          .read(householdExitControllerProvider.notifier)
          .deleteHousehold(household.id),
    );
  }
}
