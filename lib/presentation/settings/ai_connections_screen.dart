import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/cached_formats.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/proposals/proposals_providers.dart';
import 'package:our_money/presentation/settings/ai_connections_providers.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the owner's switch "Cho phép kết nối AI trong Hộ".
const ValueKey<String> aiConnectionsSwitchKey = ValueKey(
  'ai-connections-switch',
);

/// Key of the row that opens S42, "Đề xuất từ AI".
const ValueKey<String> aiConnectionsProposalsKey = ValueKey(
  'ai-connections-proposals',
);

/// Key of the button "Tạo mã kết nối".
const ValueKey<String> aiConnectionsCreateKey = ValueKey(
  'ai-connections-create',
);

/// Key of the consent dialog shown before the first code.
const ValueKey<String> aiConnectionsConsentKey = ValueKey(
  'ai-connections-consent',
);

/// Key of the button that accepts the consent.
const ValueKey<String> aiConnectionsConsentAcceptKey = ValueKey(
  'ai-connections-consent-accept',
);

/// Key of the name field of the create dialog.
const ValueKey<String> aiConnectionsNameFieldKey = ValueKey(
  'ai-connections-name',
);

/// Key of the button that creates the code.
const ValueKey<String> aiConnectionsCreateConfirmKey = ValueKey(
  'ai-connections-create-confirm',
);

/// Key of the choice of [days] in the create dialog.
ValueKey<String> aiConnectionsLifetimeKey(int days) =>
    ValueKey('ai-connections-lifetime-$days');

/// Key of `token-reveal`, the dialog that shows the new code once.
const ValueKey<String> tokenRevealKey = ValueKey('token-reveal');

/// Key of the text that shows the code in `token-reveal`.
const ValueKey<String> tokenRevealTokenKey = ValueKey('token-reveal-token');

/// Key of the button that copies the code.
const ValueKey<String> tokenRevealCopyKey = ValueKey('token-reveal-copy');

/// Key of the button that closes `token-reveal`.
const ValueKey<String> tokenRevealDoneKey = ValueKey('token-reveal-done');

/// Key of the row of connection [id].
ValueKey<String> aiConnectionRowKey(String id) => ValueKey('ai-connection-$id');

/// Key of the subtitle of an OAuth connection [id], which starts with the
/// label "claude.ai".
ValueKey<String> aiConnectionOauthLabelKey(String id) =>
    ValueKey('ai-connection-oauth-$id');

/// Key of the group "Kết nối từ claude.ai".
const ValueKey<String> aiConnectionsClaudeAiKey = ValueKey(
  'ai-connections-claude-ai',
);

/// Key of the text that shows the server address in that group.
const ValueKey<String> aiConnectionsServerUrlKey = ValueKey(
  'ai-connections-server-url',
);

/// Key of the button that copies the server address.
const ValueKey<String> aiConnectionsCopyUrlKey = ValueKey(
  'ai-connections-copy-url',
);

/// Key of the button that revokes connection [id].
ValueKey<String> aiConnectionRevokeKey(String id) =>
    ValueKey('ai-connection-revoke-$id');

/// Key of the button that confirms a revoke.
const ValueKey<String> aiConnectionRevokeConfirmKey = ValueKey(
  'ai-connection-revoke-confirm',
);

/// S41, "Kết nối AI" (Story 14.1, FR-58): the owner's switch for the
/// household, the member's own connection codes and how to make a new one.
///
/// A new code needs the household's switch on and the member's own consent
/// to `mcp` (asked once, then recorded by `recordConsent`). The code is shown
/// once in `token-reveal`; the list never holds it.
class AiConnectionsScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: AppDestination.settings,
    title: AppLocalizations.of(context).aiConnectionsTitle,
    body: (context, padding) => AiConnectionsBody(padding: padding),
  );
}

/// The content of S41, keeping [padding] clear of the bars.
class AiConnectionsBody extends ConsumerWidget {
  /// Creates the content.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(currentHouseholdProvider);
    if (state.isLoading) {
      return Padding(
        padding: padding,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final household = shownHouseholdOf(state);
    if (household == null) return const SizedBox.shrink();
    return _HouseholdConnections(household: household, padding: padding);
  }
}

class _HouseholdConnections extends ConsumerWidget {
  const new({required this.household, required this.padding});

  final CurrentHousehold household;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isOwner = household.role == HouseholdRole.owner;
    final enabled =
        ref.watch(aiConnectionsEnabledProvider(household.id)).value ?? false;
    // Watched, so the state is read before the first tap.
    final consent = ref.watch(consentStateProvider).value;
    final waiting = ref.watch(pendingProposalCountProvider);
    return ListView(
      padding: padding,
      children: [
        // The proposals the member's AI made (S42, Story 14.4).
        SettingsGroup(
          rows: [
            SettingsRow(
              key: aiConnectionsProposalsKey,
              icon: Symbols.auto_awesome_rounded,
              label: l10n.proposalsRowLabel,
              value: waiting > 0 ? '$waiting' : null,
              trailingIcon: Symbols.chevron_right_rounded,
              onTap: () => unawaited(context.push(AppRoutes.proposals)),
            ),
            SettingsRow(
              key: aiConnectionsSwitchKey,
              label: l10n.aiConnectionsEnableLabel,
              helper: isOwner
                  ? l10n.aiConnectionsEnableHelper
                  : '${l10n.aiConnectionsEnableHelper}\n'
                        '${l10n.aiConnectionsOwnerOnly}',
              value: isOwner
                  ? null
                  : (enabled ? l10n.settingOn : l10n.settingOff),
              switchValue: isOwner ? enabled : null,
              onSwitchChanged: isOwner
                  ? (value) => unawaited(_setEnabled(context, ref, value))
                  : null,
            ),
          ],
        ),
        if (!enabled)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Text(
              l10n.aiConnectionsOffMessage,
              key: const ValueKey('ai-connections-off'),
              style: AppTypography.bodyMd.copyWith(
                color: context.appColors.onSurfaceVariant,
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton(
                key: aiConnectionsCreateKey,
                // Not before the consent is known: it decides what comes
                // first, and the terms version it holds is the one to record.
                onPressed: consent == null
                    ? null
                    : () => unawaited(_create(context, ref, consent)),
                child: Text(l10n.aiConnectionsCreate),
              ),
            ),
          ),
        // Also while the switch is off: a member can still revoke a code.
        SettingsGroup(
          title: l10n.aiConnectionsListHeading,
          rows: [_ConnectionList(householdId: household.id)],
        ),
        // The address to paste into claude.ai (Story 20.2, UX-DR505).
        if (enabled) const _ClaudeAiGroup(),
      ],
    );
  }

  Future<void> _setEnabled(
    BuildContext context,
    WidgetRef ref,
    bool value,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    final result = await ref
        .read(aiConnectionsRepositoryProvider)
        .setEnabled(household.id, enabled: value);
    if (result case Err(:final error)) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    }
  }

  /// Consent (once), then the name and lifetime, then the code.
  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    ConsentState consent,
  ) async {
    final repository = ref.read(aiConnectionsRepositoryProvider);
    final locale = Localizations.localeOf(context).languageCode;
    if (!consent.mcpAccepted) {
      final agreed = await showDialog<bool>(
        context: context,
        builder: (_) => const AiConnectionsConsentDialog(),
      );
      if (agreed != true || !context.mounted) return;
      final recorded = await repository.recordConsent(
        policyVersion: consent.policy.version,
        locale: locale,
      );
      if (!context.mounted) return;
      if (recorded case Err(:final error)) {
        _showFailure(context, error);
        return;
      }
    }
    final choice = await showDialog<_NewConnection>(
      context: context,
      builder: (_) => const _CreateDialog(),
    );
    if (choice == null || !context.mounted) return;
    final created = await repository.create(
      household.id,
      label: choice.label,
      lifetimeDays: choice.days,
    );
    if (!context.mounted) return;
    switch (created) {
      case Err(:final error):
        _showFailure(context, error);
      case Ok(:final value):
        ref.invalidate(aiConnectionsListProvider(household.id));
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _TokenRevealDialog(
            token: value.token,
            url: ref.read(mcpServerUrlProvider),
          ),
        );
    }
  }
}

void _showFailure(BuildContext context, Failure failure) {
  final l10n = AppLocalizations.of(context);
  final text = failure is ConflictFailure
      ? l10n.aiConnectionsLimitReached
      : failureMessage(l10n, failure);
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// "Kết nối từ claude.ai": the server address to paste into a custom
/// connector, a copy button and the steps as a note.
class _ClaudeAiGroup extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final url = ref.watch(mcpServerUrlProvider);
    return SettingsGroup(
      key: aiConnectionsClaudeAiKey,
      title: l10n.aiConnectionsClaudeAiTitle,
      footer: l10n.aiConnectionsClaudeAiNote,
      rows: [
        // One label for screen readers that reads the whole address.
        Semantics(
          container: true,
          excludeSemantics: true,
          label: '${l10n.aiConnectionsServerAddress}: $url',
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.aiConnectionsServerAddress,
                  style: AppTypography.bodySm.copyWith(
                    color: context.appColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceXs),
                SelectableText(
                  url,
                  key: aiConnectionsServerUrlKey,
                  style: AppTypography.bodyMd.copyWith(fontFamily: 'monospace'),
                ),
              ],
            ),
          ),
        ),
      ],
      action: TonalButton(
        key: aiConnectionsCopyUrlKey,
        onPressed: () => unawaited(_copyUrl(context, url)),
        child: Text(l10n.aiConnectionsCopyAddress),
      ),
    );
  }

  Future<void> _copyUrl(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final copied = AppLocalizations.of(context).aiConnectionsAddressCopied;
    await Clipboard.setData(ClipboardData(text: url));
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(copied)));
  }
}

/// The consent to `mcp` asked before the first connection (S41, and S43 when
/// the member allows an AI app without it). Pops `true` on accept.
class AiConnectionsConsentDialog extends StatelessWidget {
  /// Creates the dialog.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: aiConnectionsConsentKey,
      title: Text(l10n.aiConnectionsConsentTitle),
      content: SingleChildScrollView(
        child: Text(l10n.aiConnectionsConsentBody),
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: aiConnectionsConsentAcceptKey,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.aiConnectionsConsentAccept),
        ),
      ],
    );
  }
}

typedef _NewConnection = ({String label, int days});

class _CreateDialog extends StatefulWidget {
  const new();

  @override
  State<_CreateDialog> createState() => _CreateDialogState();
}

class _CreateDialogState extends State<_CreateDialog> {
  final TextEditingController _name = TextEditingController();
  int _days = defaultMcpTokenLifetimeDays;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.aiConnectionsNameTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: aiConnectionsNameFieldKey,
              controller: _name,
              autofocus: true,
              maxLength: mcpTokenLabelMaxLength,
              decoration: InputDecoration(
                labelText: l10n.aiConnectionsNameLabel,
                hintText: l10n.aiConnectionsNameHint,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            Text(l10n.aiConnectionsLifetimeLabel),
            const SizedBox(height: AppSpacing.spaceSm),
            Wrap(
              spacing: AppSpacing.spaceSm,
              children: [
                for (final days in mcpTokenLifetimeDays)
                  ChoiceChip(
                    key: aiConnectionsLifetimeKey(days),
                    label: Text(l10n.aiConnectionsLifetimeDays(days)),
                    selected: _days == days,
                    onSelected: (_) => setState(() => _days = days),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: aiConnectionsCreateConfirmKey,
          onPressed: isMcpTokenLabel(_name.text)
              ? () => Navigator.of(
                  context,
                ).pop<_NewConnection>((label: _name.text.trim(), days: _days))
              : null,
          child: Text(l10n.aiConnectionsCreateConfirm),
        ),
      ],
    );
  }
}

/// `token-reveal` (UX-DR413): the new code, shown once, with a copy button
/// and the commands for Claude Code and Claude Desktop that already hold the
/// server address of the flavor. The dialog cannot be dismissed by a tap
/// outside: only "Xong" closes it, and the code is gone from the app then.
class _TokenRevealDialog extends StatelessWidget {
  const new({required this.token, required this.url});

  final String token;
  final String url;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    // The code is shown once: Android back must not lose it.
    return PopScope(
      canPop: false,
      child: AlertDialog(
        key: tokenRevealKey,
        title: Text(l10n.aiConnectionsRevealTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.aiConnectionsRevealWarning,
                style: AppTypography.bodyMd.copyWith(color: colors.error),
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              SelectableText(
                token,
                key: tokenRevealTokenKey,
                style: AppTypography.bodyMd.copyWith(fontFamily: 'monospace'),
              ),
              _CopyButton(
                key: tokenRevealCopyKey,
                text: token,
                label: l10n.aiConnectionsCopy,
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              _Instruction(
                heading: l10n.aiConnectionsClaudeCodeHeading,
                help: l10n.aiConnectionsClaudeCodeHelp,
                text: claudeCodeCommand(url: url, token: token),
                copyKey: const ValueKey('token-reveal-copy-claude-code'),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              _Instruction(
                heading: l10n.aiConnectionsClaudeDesktopHeading,
                help: l10n.aiConnectionsClaudeDesktopHelp,
                text: claudeDesktopConfig(url: url, token: token),
                copyKey: const ValueKey('token-reveal-copy-claude-desktop'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: tokenRevealDoneKey,
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.aiConnectionsDone),
          ),
        ],
      ),
    );
  }
}

class _Instruction extends StatelessWidget {
  const new({
    required this.heading,
    required this.help,
    required this.text,
    required this.copyKey,
  });

  final String heading;
  final String help;
  final String text;
  final Key copyKey;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(heading, style: AppTypography.labelLg),
      Text(help, style: AppTypography.bodyMd),
      SelectableText(
        text,
        style: AppTypography.bodyMd.copyWith(fontFamily: 'monospace'),
      ),
      _CopyButton(
        key: copyKey,
        text: text,
        label: AppLocalizations.of(context).aiConnectionsCopy,
      ),
    ],
  );
}

class _CopyButton extends StatelessWidget {
  const new({super.key, required this.text, required this.label});

  final String text;
  final String label;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () async {
      final messenger = ScaffoldMessenger.maybeOf(context);
      final copied = AppLocalizations.of(context).aiConnectionsCopied;
      await Clipboard.setData(ClipboardData(text: text));
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(copied)));
    },
    child: Text(label),
  );
}

class _ConnectionList extends ConsumerWidget {
  const new({required this.householdId});

  final String householdId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final connections = ref.watch(aiConnectionsListProvider(householdId));
    return connections.when(
      loading: () => Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Text(
          l10n.aiConnectionsLoading,
          key: const ValueKey('ai-connections-loading'),
        ),
      ),
      error: (_, _) => _loadError(context, ref, const SyncRejectedFailure()),
      data: (result) => switch (result) {
        Err(:final error) => _loadError(context, ref, error),
        Ok(:final value) when value.isEmpty => Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceMd),
          child: Text(
            l10n.aiConnectionsEmpty,
            key: const ValueKey('ai-connections-empty'),
          ),
        ),
        Ok(:final value) => Column(
          children: [
            for (final (index, item) in value.indexed) ...[
              if (index > 0)
                Divider(
                  height: GroupedListTokens.dividerHeight,
                  indent: GroupedListTokens.textInset,
                  color: context.appColors.outlineVariant,
                ),
              _ConnectionRow(householdId: householdId, connection: item),
            ],
          ],
        ),
      },
    );
  }

  Widget _loadError(BuildContext context, WidgetRef ref, Failure failure) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            failureMessage(l10n, failure),
            key: const ValueKey('ai-connections-load-error'),
          ),
          TextButton(
            key: const ValueKey('ai-connections-retry'),
            onPressed: () =>
                ref.invalidate(aiConnectionsListProvider(householdId)),
            child: Text(l10n.aiConnectionsRetry),
          ),
        ],
      ),
    );
  }
}

class _ConnectionRow extends ConsumerWidget {
  const new({required this.householdId, required this.connection});

  final String householdId;
  final McpConnection connection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final format = dateYMMMdFormatOf(
      Localizations.localeOf(context).toString(),
    );
    final lastUsed = connection.lastUsedAt;
    final expires = l10n.aiConnectionsExpires(
      format.format(connection.expiresAt.toLocal()),
    );
    final used = lastUsed == null
        ? l10n.aiConnectionsNeverUsed
        : l10n.aiConnectionsLastUsed(format.format(lastUsed.toLocal()));
    return ListTile(
      key: aiConnectionRowKey(connection.id),
      title: Text(connection.label),
      subtitle: Text(
        connection.kind == McpConnectionKind.oauth
            ? '${l10n.aiConnectionsOauthLabel} · $expires · $used'
            : '$expires · $used',
        key: connection.kind == McpConnectionKind.oauth
            ? aiConnectionOauthLabelKey(connection.id)
            : null,
      ),
      trailing: TextButton(
        key: aiConnectionRevokeKey(connection.id),
        onPressed: () => unawaited(_revoke(context, ref)),
        child: Text(l10n.aiConnectionsRevoke),
      ),
    );
  }

  Future<void> _revoke(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.aiConnectionsRevokeTitle),
        content: Text(l10n.aiConnectionsRevokeMessage),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: aiConnectionRevokeConfirmKey,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.aiConnectionsRevoke),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final result = await ref
        .read(aiConnectionsRepositoryProvider)
        .revoke(connection.id);
    if (!context.mounted) return;
    if (result case Err(:final error)) {
      _showFailure(context, error);
      return;
    }
    ref.invalidate(aiConnectionsListProvider(householdId));
  }
}
