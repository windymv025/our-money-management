import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/admin/admin_fraud.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_page_frame.dart';
import 'package:our_money/presentation/admin/admin_providers.dart';
import 'package:our_money/presentation/admin/admin_reason_dialog.dart';
import 'package:our_money/presentation/admin/admin_reauth.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the fraud flags page.
const Key adminFraudPageKey = ValueKey('admin-page-fraud');

/// Key of the "no open flag" state.
const Key adminFraudEmptyKey = ValueKey('admin-fraud-empty');

/// Key of the failure state.
const Key adminFraudFailedKey = ValueKey('admin-fraud-failed');

/// Key of the row of the flag [id].
Key adminFraudRowKey(String id) => ValueKey('admin-fraud-row-$id');

/// Key of the "Bỏ qua" button of the flag [id].
Key adminFraudDismissKey(String id) => ValueKey('admin-fraud-dismiss-$id');

/// Key of the "Đã xử lý" button of the flag [id].
Key adminFraudResolveKey(String id) => ValueKey('admin-fraud-resolve-$id');

/// The plain sentence for [flag], by its kind.
String adminFraudSentence(
  AppLocalizations l10n,
  AdminFraudFlag flag,
) => switch (flag.kind) {
  'shared_device' => l10n.adminFraudSharedDevice(flag.count('account_count')),
  'redeem_burst' => l10n.adminFraudRedeemBurst(flag.count('count')),
  'app_check_failures' => l10n.adminFraudAppCheckFailures(flag.count('count')),
  'refund_after_use' => l10n.adminFraudRefundAfterUse(
    flag.count('active_days'),
  ),
  'plan_mismatch' => l10n.adminFraudPlanMismatch,
  _ => flag.kind,
};

/// S60, "Dấu hiệu gian lận" (Story 18.7, FR-71, UX-DR480): the open flags in
/// plain sentences with the user's email, the time and the counts. A tap opens
/// the user (S58), where the actions of Story 18.5 are. "Bỏ qua" or "Đã xử lý"
/// closes a flag with a required note; it changes only the flag.
class AdminFraudPage extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final flags = ref.watch(adminFraudFlagsProvider);
    return KeyedSubtree(
      key: adminFraudPageKey,
      child: switch (flags) {
        AsyncData(value: Ok(value: final list)) =>
          list.isEmpty
              ? EmptyState(
                  key: adminFraudEmptyKey,
                  icon: Symbols.flag_rounded,
                  title: l10n.adminFraudEmptyTitle,
                  body: '',
                )
              : AdminPageFrame(child: _FlagList(flags: list)),
        AsyncData() || AsyncError() => EmptyState(
          key: adminFraudFailedKey,
          icon: Symbols.error_rounded,
          title: l10n.adminFraudFailed,
          body: '',
          action: TextButton(
            onPressed: () => ref.invalidate(adminFraudFlagsProvider),
            child: Text(l10n.authTryAgain),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _FlagList extends ConsumerWidget {
  const new({required this.flags});

  final List<AdminFraudFlag> flags;

  Future<void> _close(
    BuildContext context,
    WidgetRef ref,
    AdminFraudFlag flag,
    AdminFlagResolution resolution,
  ) async {
    final l10n = AppLocalizations.of(context);
    final dismiss = resolution == AdminFlagResolution.dismissed;
    final input = await showDialog<AdminReasonInput>(
      context: context,
      builder: (_) => AdminReasonDialog(
        title: dismiss ? l10n.adminFraudDismiss : l10n.adminFraudResolve,
        body: dismiss ? l10n.adminFraudDismissBody : l10n.adminFraudResolveBody,
      ),
    );
    if (input == null || !context.mounted) return;
    final result = await runAdminWithReauth<void>(
      context,
      ref,
      () => ref
          .read(adminApiProvider)
          .resolveFraudFlag(
            id: flag.id,
            status: resolution,
            note: input.reason,
          ),
    );
    if (!context.mounted) return;
    final text = switch (result) {
      Ok() => l10n.adminFraudDone,
      Err(:final error) => adminFailureText(l10n, error),
    };
    if (result case Ok()) ref.invalidate(adminFraudFlagsProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    return GroupedListSection(
      title: l10n.adminFraudHeading,
      rows: [
        for (final flag in flags)
          SettingsRow(
            key: adminFraudRowKey(flag.id),
            icon: Symbols.flag_rounded,
            label: adminFraudSentence(l10n, flag),
            value: l10n.adminFraudValue(
              flag.email.isEmpty ? flag.uid : flag.email,
              adminTimeText(flag.createdAt, language, '-'),
            ),
            footer: Wrap(
              spacing: AppSpacing.spaceSm,
              children: [
                TextButton(
                  key: adminFraudDismissKey(flag.id),
                  onPressed: () =>
                      _close(context, ref, flag, AdminFlagResolution.dismissed),
                  child: Text(l10n.adminFraudDismiss),
                ),
                TextButton(
                  key: adminFraudResolveKey(flag.id),
                  onPressed: () =>
                      _close(context, ref, flag, AdminFlagResolution.resolved),
                  child: Text(l10n.adminFraudResolve),
                ),
              ],
            ),
            onTap: () => context.go(AppRoutes.adminUserPath(flag.uid)),
          ),
      ],
    );
  }
}
