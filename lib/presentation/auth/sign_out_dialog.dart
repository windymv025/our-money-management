import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the progress ring on the status line of S36.
const double signOutProgressSize = 20;

/// Opens S36, the sign-out dialog, from S34 or the sidebar's account menu.
///
/// Once S36 closes after signing out, it calls
/// [SignOutController.finish], which lets the router go to S1; any other
/// way of closing it ("Huỷ", the barrier, back) calls
/// [SignOutController.cancel].
Future<void> showSignOutDialog(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final signedOut = await showDialog<bool>(
    context: context,
    builder: (_) => const SignOutDialog(),
  );
  final controller = container.read(signOutControllerProvider.notifier);
  if (signedOut ?? false) {
    controller.finish();
  } else {
    controller.cancel();
  }
}

/// S36 (FR-1): asks before signing out, and never signs out while changes
/// on this device are not on the server yet.
///
/// - Every change synced: "Đăng xuất khỏi máy này?", "Huỷ" and "Đăng xuất".
/// - Some changes not synced: "Còn N thay đổi chưa đồng bộ", "Huỷ" and
///   "Đồng bộ rồi đăng xuất" only. Choosing it shows "Đang đồng bộ, còn N
///   thay đổi…" (offline: "Đang chờ có mạng để đồng bộ N thay đổi…") with a
///   progress ring and keeps "Huỷ"; at 0 it signs out by itself, however
///   long that takes.
/// - Signing out: "Đang đăng xuất…" with a progress ring, both buttons off,
///   and the dialog cannot be closed.
/// - Signing out failed: "Không đăng xuất được. Hãy thử lại." and the
///   buttons on again.
///
/// While changes the server refused are kept on this device (every
/// household, Story 3.12), the body adds "N thay đổi không đồng bộ được
/// trên máy này sẽ bị bỏ khi đăng xuất.": signing out drops them.
///
/// The content follows the count as it changes. Show it with
/// [showSignOutDialog].
class SignOutDialog extends ConsumerWidget {
  /// Creates S36.
  const new({super.key});

  Future<void> _confirm(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final controller = ref.read(signOutControllerProvider.notifier);
    final done = await controller.signOut();
    if (!done) return;
    if (navigator.mounted && (route?.isCurrent ?? false)) {
      navigator.pop(true);
    } else {
      // S36 is gone already: nothing to close, so let the router move on.
      controller.finish();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final phase = ref.watch(signOutControllerProvider);
    final countValue = ref.watch(pendingChangeCountProvider).value;
    final refused = ref.watch(
      syncIssuesProvider.select((issues) => issues.value?.lostIfDropped() ?? 0),
    );
    final count = countValue ?? 0;
    final pending = count > 0;
    final signingOut = phase == SignOutPhase.signingOut;
    final waiting = phase == SignOutPhase.waitingForSync;
    final offline = ref.watch(
      isOnlineProvider.select((online) => online.value == false),
    );
    final status = switch (phase) {
      SignOutPhase.idle => null,
      SignOutPhase.waitingForSync => _ProgressLine(
        offline
            ? l10n.signOutWaitingForNetwork(count)
            : l10n.signOutSyncing(count),
      ),
      SignOutPhase.signingOut => _ProgressLine(l10n.signOutInProgress),
      SignOutPhase.failed => Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Symbols.error_rounded,
              size: signOutProgressSize,
              color: colors.error,
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            Expanded(
              child: Text(
                l10n.signOutFailed,
                style: AppTypography.bodyMd.copyWith(color: colors.error),
              ),
            ),
          ],
        ),
      ),
    };
    return PopScope<bool>(
      canPop: !signingOut,
      // Closed any other way than after signing out: stop now, before an
      // async gap in which the count could reach 0 and start signing out.
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && result != true) {
          ref.read(signOutControllerProvider.notifier).cancel();
        }
      },
      child: ConfirmDialog(
        title: pending ? l10n.signOutPendingTitle(count) : l10n.signOutTitle,
        body: [
          if (pending) l10n.signOutPendingBody else l10n.signOutBody,
          if (refused > 0) l10n.signOutRejectedBody(refused),
        ].join(' '),
        status: status,
        actions: [
          TextButton(
            autofocus: true,
            onPressed: signingOut ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          if (!waiting)
            TextButton(
              // Off until the count is known.
              onPressed: signingOut || countValue == null
                  ? null
                  : () => _confirm(context, ref),
              child: Text(
                pending ? l10n.signOutSyncThenSignOut : l10n.signOutAction,
              ),
            ),
        ],
      ),
    );
  }
}

/// A progress ring and [text], read by screen readers as it changes.
class _ProgressLine extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: signOutProgressSize,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          Expanded(
            child: Text(
              text,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
