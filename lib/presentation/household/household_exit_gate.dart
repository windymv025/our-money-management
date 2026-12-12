import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/household/household_exit_controller.dart';
import 'package:our_money/presentation/import_export/export_controller.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/sync/offline_banner.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Shows, instead of [child], the screens of a membership that ended
/// ([HouseholdExitController], Story 2.7):
///
/// - [HouseholdExitPhase.notice]: "Bạn không còn trong Hộ {household}"
///   ("… trong một Hộ" when the name is not known), or, for a household the
///   owner deleted ([HouseholdExitReason.deleted], Story 5.3), "Hộ
///   {household} đã bị xoá" ("Hộ này đã bị xoá"), why, and "Đã hiểu",
///   which starts the cleaning. While N changes of that household wait to
///   sync, it says so, and its button is "Bỏ N thay đổi", which drops
///   them first. While changes of that household the server refused are
///   kept on this device, it says how many will be dropped (Story 3.12).
///   While either kind is kept, "Xuất ra file" next to it exports them
///   first (Story 5.1), dropping nothing;
/// - [HouseholdExitPhase.cleaning]: a progress ring and "Đang xoá dữ liệu
///   Hộ khỏi máy…", with the count of changes still waiting in the other
///   households while it is above 0;
/// - otherwise [child] as it is.
///
/// Placed in the `builder` of the app, around the router (inside
/// `UpdateRequiredGate`): while it shows, nothing else of the app is built.
class HouseholdExitGate extends ConsumerWidget {
  /// Creates the gate around [child].
  const new({super.key, required this.child});

  /// The app: the router and everything it shows.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exit = ref.watch(householdExitControllerProvider);
    return switch (exit.phase) {
      HouseholdExitPhase.notice => _HouseholdExitPage(
        title: _titleOf(
          AppLocalizations.of(context),
          exit.householdName,
          exit.reason,
        ),
        child: _Notice(
          onAcknowledge: () =>
              ref.read(householdExitControllerProvider.notifier).acknowledge(),
        ),
      ),
      HouseholdExitPhase.cleaning => _HouseholdExitPage(
        title: AppLocalizations.of(context).householdExitCleaning,
        child: const _Cleaning(),
      ),
      HouseholdExitPhase.idle || HouseholdExitPhase.leaving => child,
    };
  }

  static String _titleOf(
    AppLocalizations l10n,
    String? household,
    HouseholdExitReason reason,
  ) => switch ((reason, household)) {
    (HouseholdExitReason.ended, null) => l10n.householdExitTitleUnnamed,
    (HouseholdExitReason.ended, final String name) => l10n.householdExitTitle(
      name,
    ),
    (HouseholdExitReason.deleted, null) => l10n.householdDeletedTitleUnnamed,
    (HouseholdExitReason.deleted, final String name) =>
      l10n.householdDeletedTitle(name),
  };
}

/// A centred column at most [mediumMaxContentWidth] wide, scrolling when
/// large text makes it taller than the screen, under the [OfflineBanner].
/// It lives outside the Navigator, so it scopes and names its own route
/// ([title]).
class _HouseholdExitPage extends StatelessWidget {
  const new({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    scopesRoute: true,
    namesRoute: true,
    explicitChildNodes: true,
    label: title,
    child: Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const OfflineBanner(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const padding = EdgeInsets.all(AppSpacing.margin);
                  return SingleChildScrollView(
                    padding: padding,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - padding.vertical)
                            .clamp(0.0, double.infinity),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: mediumMaxContentWidth,
                          ),
                          child: child,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "Bạn không còn trong Hộ …" or "Hộ … đã bị xoá", why, and "Đã hiểu"
/// ([onAcknowledge]); with
/// changes of that household waiting, how many and "Bỏ N thay đổi"; with
/// changes waiting or refused, "Xuất ra file" (`household-exit-export`)
/// next to it: every unsynced transaction of that household
/// ([PendingChangesRepository.unsyncedTransactionsOf]) to an `.xlsx` file,
/// accounts and categories by ID (the household's ledger is gone).
class _Notice extends ConsumerWidget {
  const new({required this.onAcknowledge});

  final VoidCallback onAcknowledge;

  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    String householdId,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final repository = ref.read(pendingChangesRepositoryProvider);
    final shared = await exportUnsynced(
      ref,
      l10n: l10n,
      transactions: () => repository.unsyncedTransactionsOf(householdId),
    );
    if (shared || messenger == null || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('export-failed-snackbar'),
          content: Text(l10n.exportFailed),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final name = ref.watch(
      householdExitControllerProvider.select((s) => s.householdName),
    );
    final householdId = ref.watch(
      householdExitControllerProvider.select((s) => s.householdId),
    );
    final reason = ref.watch(
      householdExitControllerProvider.select((s) => s.reason),
    );
    final waiting = householdId == null
        ? 0
        : ref.watch(
            pendingChangesProvider.select(
              (changes) => changes.value?.of(householdId) ?? 0,
            ),
          );
    final refused = householdId == null
        ? 0
        : ref.watch(
            syncIssuesProvider.select(
              (issues) => issues.value?.lostIfDropped(householdId) ?? 0,
            ),
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            HouseholdExitGate._titleOf(l10n, name, reason),
            style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Text(
          switch (reason) {
            HouseholdExitReason.ended => l10n.householdExitBody,
            HouseholdExitReason.deleted => l10n.householdDeletedBody,
          },
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        if (waiting > 0) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            l10n.householdExitPendingBody(waiting),
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        if (refused > 0) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            l10n.householdExitRejectedBody(refused),
            key: const ValueKey('household-exit-rejected'),
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: AppSpacing.spaceLg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            if (householdId != null && (waiting > 0 || refused > 0))
              TonalButton(
                key: const ValueKey('household-exit-export'),
                onPressed: () => unawaited(_export(context, ref, householdId)),
                child: Text(l10n.exportToFile, textAlign: TextAlign.center),
              ),
            FilledButton(
              autofocus: true,
              onPressed: onAcknowledge,
              child: Text(
                waiting > 0
                    ? l10n.householdExitDiscard(waiting)
                    : l10n.householdExitConfirm,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A progress ring over "Đang xoá dữ liệu Hộ khỏi máy…", and the count of
/// changes waiting in the other households while it is above 0.
class _Cleaning extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final householdId = ref.watch(
      householdExitControllerProvider.select((s) => s.householdId),
    );
    final pending = ref.watch(
      pendingChangesProvider.select((value) {
        final changes = value.value;
        if (changes == null) return 0;
        return changes.total -
            (householdId == null ? 0 : changes.of(householdId));
      }),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: CircularProgressIndicator()),
        const SizedBox(height: AppSpacing.spaceMd),
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.householdExitCleaning,
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
            textAlign: TextAlign.center,
          ),
        ),
        if (pending > 0) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            l10n.pendingSyncCount(pending),
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
