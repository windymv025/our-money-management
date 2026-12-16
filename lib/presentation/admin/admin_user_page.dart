import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_user.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_page_frame.dart';
import 'package:our_money/presentation/admin/admin_providers.dart';
import 'package:our_money/presentation/admin/admin_reason_dialog.dart';
import 'package:our_money/presentation/admin/admin_reauth.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/services/admin_api.dart';

/// Key of the user page.
const Key adminUserPageKey = ValueKey('admin-page-user');

/// Key of the "not found" state.
const Key adminUserNotFoundKey = ValueKey('admin-user-not-found');

/// Key of the failure state.
const Key adminUserFailedKey = ValueKey('admin-user-failed');

/// Key of "Về danh sách người dùng".
const Key adminUserBackKey = ValueKey('admin-user-back');

/// Key of the group card [id] (`account`, `households`, `sources`, `flags`,
/// `actions`, `audit`).
Key adminUserGroupKey(String id) => ValueKey('admin-user-group-$id');

/// Key of the action row [id] (`grant`, `lock`, `block`).
Key adminActionKey(String id) => ValueKey('admin-action-$id');

/// Key of "Thu hồi" on the source [id].
Key adminSourceRevokeKey(String id) => ValueKey('admin-source-revoke-$id');

/// Key of the source row [id].
Key adminSourceRowKey(String id) => ValueKey('admin-source-row-$id');

/// Key of "Mở Google Play Console".
const Key adminOpenPlayConsoleKey = ValueKey('admin-open-play-console');

/// Key of "Mở RevenueCat".
const Key adminOpenRevenueCatKey = ValueKey('admin-open-revenuecat');

/// S58, one user (Story 18.5, FR-71, UX-DR478): who they are, their
/// households (short IDs and roles, never names), their Plan sources, open
/// fraud flags and the last admin log rows, and the actions: give Premium,
/// revoke a gift or promo source, lock the account, block code redemption.
/// Each action asks for a reason in a `confirm-dialog`, and for a recent
/// sign-in once. A store source has no revoke, only links to Play Console
/// and RevenueCat. Two columns on expanded windows.
class AdminUserPage extends ConsumerWidget {
  /// Creates the page for the user [uid].
  const new({super.key, required this.uid});

  /// The user shown.
  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(adminUserDetailProvider(uid));
    final body = switch (detail) {
      AsyncData(value: Ok(:final value)) => _UserContent(detail: value),
      AsyncData(value: Err(error: AdminFailure.notFound)) => EmptyState(
        key: adminUserNotFoundKey,
        icon: Symbols.person_off_rounded,
        title: l10n.adminUserNotFound,
        body: '',
      ),
      AsyncData() || AsyncError() => EmptyState(
        key: adminUserFailedKey,
        icon: Symbols.error_rounded,
        title: l10n.adminUserFailed,
        body: '',
        action: TextButton(
          onPressed: () => ref.invalidate(adminUserDetailProvider(uid)),
          child: Text(l10n.authTryAgain),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
    return KeyedSubtree(
      key: adminUserPageKey,
      child: switch (detail) {
        AsyncData(value: Ok()) => body,
        _ => Column(
          children: [
            const _BackButton(),
            Expanded(child: body),
          ],
        ),
      },
    );
  }
}

class _BackButton extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceSm),
        child: TextButton.icon(
          key: adminUserBackKey,
          onPressed: () => context.go(AppRoutes.adminUsers),
          icon: const Icon(Symbols.arrow_back_rounded),
          label: Text(l10n.adminUserBackToList),
        ),
      ),
    );
  }
}

/// What an action sends, once the admin gave a reason.
typedef _Send = Future<Result<void, AdminFailure>> Function(
  AdminReasonInput input,
);

class _UserContent extends ConsumerWidget {
  const new({required this.detail});

  final AdminUserDetail detail;

  Future<void> _act(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String body,
    required _Send send,
    bool askDuration = false,
  }) async {
    final input = await showDialog<AdminReasonInput>(
      context: context,
      builder: (_) =>
          AdminReasonDialog(title: title, body: body, askDuration: askDuration),
    );
    if (input == null || !context.mounted) return;
    final result = await runAdminWithReauth<void>(
      context,
      ref,
      () => send(input),
    );
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final text = switch (result) {
      Ok() => l10n.adminActionDone,
      Err(:final error) => adminFailureText(l10n, error),
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
    if (result is Ok) ref.invalidate(adminUserDetailProvider(detail.uid));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final api = ref.watch(adminApiProvider);
    final expanded =
        WindowClass.fromWidth(MediaQuery.sizeOf(context).width) ==
        WindowClass.expanded;

    final account = _accountSection(l10n, language);
    final households = _householdsSection(l10n);
    final sources = _sourcesSection(context, ref, l10n, language, api);
    final flags = _flagsSection(l10n, language);
    final actions = _actionsSection(context, ref, l10n, api);
    final audit = _auditSection(l10n, language);

    final content = expanded
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: GroupedList(sections: [account, households, flags]),
              ),
              const SizedBox(width: AppSpacing.marginDesktop),
              Expanded(child: GroupedList(sections: [sources, actions, audit])),
            ],
          )
        : GroupedList(
            sections: [account, households, sources, flags, actions, audit],
          );
    return AdminPageFrame(
      maxWidth: adminPageMaxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: _BackButton(),
          ),
          content,
        ],
      ),
    );
  }

  Widget _accountSection(AppLocalizations l10n, AppLanguage language) {
    final none = l10n.adminUserNeverActive;
    return GroupedListSection(
      key: adminUserGroupKey('account'),
      title: l10n.adminUserGroupAccount,
      rows: [
        SettingsRow(label: l10n.adminUserEmail, value: detail.email),
        SettingsRow(
          label: l10n.adminUserCreated,
          value: adminTimeText(detail.createdAt, language, '-'),
        ),
        SettingsRow(
          label: l10n.adminUserLastActive,
          value: adminDayText(detail.lastActiveOn, language, none),
        ),
        SettingsRow(
          label: l10n.adminUserActiveDays,
          value: '${detail.activeDays30}',
        ),
        SettingsRow(
          label: l10n.adminUserPlatforms,
          value: detail.platforms.isEmpty ? '-' : detail.platforms.join(', '),
        ),
        SettingsRow(
          label: l10n.adminUserPlan,
          value: adminTierLabel(l10n, detail.plan.tier),
        ),
        SettingsRow(
          label: l10n.adminUserStatus,
          value: detail.disabled
              ? l10n.adminUserStatusLocked
              : l10n.adminUserStatusActive,
        ),
        SettingsRow(
          label: l10n.adminUserRedeem,
          value: detail.redeemBlocked
              ? l10n.adminUserRedeemBlocked
              : l10n.adminUserRedeemAllowed,
        ),
      ],
    );
  }

  Widget _householdsSection(AppLocalizations l10n) {
    String roleLabel(String role) => switch (role) {
      'owner' => l10n.roleOwner,
      'editor' => l10n.roleEditor,
      _ => l10n.roleViewer,
    };
    return GroupedListSection(
      key: adminUserGroupKey('households'),
      title: l10n.adminUserGroupHouseholds,
      rows: detail.households.isEmpty
          ? [SettingsRow(label: l10n.adminUserNoHouseholds)]
          : [
              for (final household in detail.households)
                SettingsRow(
                  label: l10n.adminUserHouseholdLabel(household.id),
                  value: l10n.adminUserHouseholdValue(
                    roleLabel(household.role),
                    household.memberCount,
                  ),
                ),
            ],
    );
  }

  Widget _sourcesSection(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AppLanguage language,
    AdminApi api,
  ) {
    String stateLabel(AdminUserSource source) => switch (source.state) {
      AdminSourceState.active => l10n.adminSourceStateActive,
      AdminSourceState.expired => l10n.adminSourceStateExpired,
      AdminSourceState.revoked => l10n.adminSourceStateRevoked,
    };
    Widget? footer(AdminUserSource source) {
      if (source.kind == AdminSourceKind.store) {
        return Wrap(
          spacing: AppSpacing.spaceSm,
          children: [
            TextButton(
              key: adminOpenPlayConsoleKey,
              onPressed: () => ref.read(linkOpenerProvider)(
                ref.read(playConsoleLinkProvider),
              ),
              child: Text(l10n.adminOpenPlayConsole),
            ),
            TextButton(
              key: adminOpenRevenueCatKey,
              onPressed: () => ref.read(linkOpenerProvider)(
                ref.read(revenueCatLinkProvider),
              ),
              child: Text(l10n.adminOpenRevenueCat),
            ),
          ],
        );
      }
      if (!source.canRevoke) return null;
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TonalButton(
          key: adminSourceRevokeKey(source.id),
          onPressed: () => _act(
            context,
            ref,
            title: l10n.adminActionRevoke,
            body: l10n.adminDialogRevokeBody,
            send: (input) => api.revokeEntitlement(
              entitlementId: source.id,
              reason: input.reason,
            ),
          ),
          child: Text(l10n.adminActionRevoke),
        ),
      );
    }

    String expiry(AdminUserSource source) => source.expiresAt == null
        ? l10n.adminSourceLifetime
        : l10n.adminSourceExpires(
            adminTimeText(source.expiresAt, language, '-'),
          );

    String helperOf(AdminUserSource source) {
      final lines = <String>[
        if (source.kind == AdminSourceKind.store) l10n.adminStoreSourceHint,
        if (source.appliedHid case final hid?)
          l10n.adminSourceAppliedTo(hid.length > 8 ? hid.substring(0, 8) : hid)
        else
          l10n.adminSourceUnapplied,
        if (source.reason case final reason? when reason.isNotEmpty)
          l10n.adminSourceReason(reason),
      ];
      return lines.join('\n');
    }

    return GroupedListSection(
      key: adminUserGroupKey('sources'),
      title: l10n.adminUserGroupSources,
      rows: detail.sources.isEmpty
          ? [SettingsRow(label: l10n.adminUserNoSources)]
          : [
              for (final source in detail.sources)
                SettingsRow(
                  key: adminSourceRowKey(source.id),
                  label: l10n.adminSourceTitle(
                    adminSourceKindLabel(l10n, source.kind),
                    adminTierLabel(l10n, source.tier),
                  ),
                  value: '${stateLabel(source)} · ${expiry(source)}',
                  helper: helperOf(source),
                  footer: footer(source),
                ),
            ],
    );
  }

  Widget _flagsSection(AppLocalizations l10n, AppLanguage language) {
    String kindLabel(String kind) => switch (kind) {
      'shared_device' => l10n.adminFlagSharedDevice,
      'redeem_burst' => l10n.adminFlagRedeemBurst,
      'app_check_failures' => l10n.adminFlagAppCheckFailures,
      'refund_after_use' => l10n.adminFlagRefundAfterUse,
      'plan_mismatch' => l10n.adminFlagPlanMismatch,
      _ => kind,
    };
    return GroupedListSection(
      key: adminUserGroupKey('flags'),
      title: l10n.adminUserGroupFlags,
      rows: detail.fraudFlags.isEmpty
          ? [SettingsRow(label: l10n.adminUserNoFlags)]
          : [
              for (final flag in detail.fraudFlags)
                SettingsRow(
                  label: kindLabel(flag.kind),
                  value: adminTimeText(flag.createdAt, language, '-'),
                  icon: Symbols.flag_rounded,
                ),
            ],
    );
  }

  Widget _actionsSection(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AdminApi api,
  ) {
    final uid = detail.uid;
    return GroupedListSection(
      key: adminUserGroupKey('actions'),
      title: l10n.adminUserGroupActions,
      rows: [
        SettingsRow(
          key: adminActionKey('grant'),
          icon: Symbols.redeem_rounded,
          label: l10n.adminActionGrant,
          onTap: () => _act(
            context,
            ref,
            title: l10n.adminActionGrant,
            body: l10n.adminDialogGrantBody,
            askDuration: true,
            send: (input) => api.grantPlan(
              uid: uid,
              duration: input.duration ?? AdminGrantDuration.month1,
              reason: input.reason,
            ),
          ),
        ),
        SettingsRow(
          key: adminActionKey('lock'),
          icon: detail.disabled
              ? Symbols.lock_open_rounded
              : Symbols.lock_rounded,
          label: detail.disabled
              ? l10n.adminActionUnlock
              : l10n.adminActionLock,
          onTap: () => _act(
            context,
            ref,
            title: detail.disabled
                ? l10n.adminActionUnlock
                : l10n.adminActionLock,
            body: detail.disabled
                ? l10n.adminDialogUnlockBody
                : l10n.adminDialogLockBody,
            send: (input) => api.setUserDisabled(
              uid: uid,
              disabled: !detail.disabled,
              reason: input.reason,
            ),
          ),
        ),
        SettingsRow(
          key: adminActionKey('block'),
          icon: Symbols.block_rounded,
          label: detail.redeemBlocked
              ? l10n.adminActionUnblock
              : l10n.adminActionBlock,
          onTap: () => _act(
            context,
            ref,
            title: detail.redeemBlocked
                ? l10n.adminActionUnblock
                : l10n.adminActionBlock,
            body: detail.redeemBlocked
                ? l10n.adminDialogUnblockBody
                : l10n.adminDialogBlockBody,
            send: (input) => api.setRedeemBlocked(
              uid: uid,
              blocked: !detail.redeemBlocked,
              reason: input.reason,
            ),
          ),
        ),
      ],
    );
  }

  Widget _auditSection(AppLocalizations l10n, AppLanguage language) {
    String actionLabel(AdminUserAuditRow row) {
      final what = switch (row.action) {
        'adminGrantPlan' => l10n.adminAuditGrant,
        'adminRevokeEntitlement' => l10n.adminAuditRevoke,
        'adminSetUserDisabled' => l10n.adminAuditDisable,
        'adminSetRedeemBlocked' => l10n.adminAuditBlock,
        _ => row.action,
      };
      return row.result == 'failed' ? l10n.adminAuditFailedSuffix(what) : what;
    }

    return GroupedListSection(
      key: adminUserGroupKey('audit'),
      title: l10n.adminUserGroupAudit,
      rows: detail.audit.isEmpty
          ? [SettingsRow(label: l10n.adminUserNoAudit)]
          : [
              for (final row in detail.audit)
                SettingsRow(
                  label: actionLabel(row),
                  value: [
                    adminTimeText(row.at, language, '-'),
                    if (row.reason case final reason? when reason.isNotEmpty)
                      reason,
                  ].join(' · '),
                ),
            ],
    );
  }
}
