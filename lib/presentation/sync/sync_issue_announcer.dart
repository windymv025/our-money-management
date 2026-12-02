import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/sync/sync_reason_text.dart';

/// Tells the user once, without blocking anything, about each new sync
/// issue of the open household (Story 3.12, UX-DR255): a refused change
/// whose reason is known, or a transaction whose edit another edit
/// overwrote ([SyncReview.toAnnounce]).
///
/// One snackbar (key `sync-issue-snackbar`, no action, so it takes no
/// focus) for all that is new at once, after any snackbar already shown:
/// for one, "1 thay đổi bị từ chối: " and the title of its reason ("Bản
/// sửa của bạn không được giữ — xem Lịch sử sửa" for an edit not kept);
/// for several, "N thay đổi cần xem lại". Then they are
/// marked told ([SyncIssuesRepository.markAnnounced]). Placed around the
/// app shell, so it runs while the app shows a household.
class SyncIssueAnnouncer extends ConsumerStatefulWidget {
  /// Creates the announcer around [child].
  const new({super.key, required this.child});

  /// What it shows: the shell.
  final Widget child;

  @override
  ConsumerState<SyncIssueAnnouncer> createState() => _SyncIssueAnnouncerState();
}

class _SyncIssueAnnouncerState extends ConsumerState<SyncIssueAnnouncer> {
  /// The keys told in this run, so one is never told twice while its
  /// told flag is on its way.
  final Set<String> _told = {};

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      syncReviewProvider,
      (_, review) => _announce(review),
      fireImmediately: true,
    );
  }

  void _announce(SyncReview review) {
    final fresh = [
      for (final item in review.toAnnounce)
        if (!_told.contains(item.key)) item,
    ];
    if (fresh.isEmpty) return;
    final householdId = ref.read(ledgerScopeProvider)?.householdId;
    if (householdId == null) return;
    _told.addAll(fresh.map((item) => item.key));
    // Not while building: after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      final l10n = AppLocalizations.of(context);
      final String message;
      if (fresh.length == 1) {
        final item = fresh.single;
        message = item.lost
            ? l10n.syncLostEdit
            : l10n.syncIssueRefusedOne(syncReasonTitle(l10n, item.reason));
      } else {
        final count = ref.read(syncReviewProvider).count;
        message = l10n.syncReviewCount(
          count > fresh.length ? count : fresh.length,
        );
      }
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('sync-issue-snackbar'),
          content: Text(message),
        ),
      );
      unawaited(
        ref.read(syncIssuesRepositoryProvider).markAnnounced(householdId, {
          for (final item in fresh) item.key,
        }),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
