import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household_choice.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/ai_connections/mcp_authorize_providers.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/settings/ai_connections_providers.dart';
import 'package:our_money/presentation/settings/ai_connections_screen.dart'
    show AiConnectionsConsentDialog;
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the button "Cho phép".
const ValueKey<String> mcpAuthorizeAllowKey = ValueKey('mcp-authorize-allow');

/// Key of the button "Từ chối".
const ValueKey<String> mcpAuthorizeDenyKey = ValueKey('mcp-authorize-deny');

/// Key of the text that names the AI app.
const ValueKey<String> mcpAuthorizeIntroKey = ValueKey('mcp-authorize-intro');

/// Key of the message that says AI connections are off in the household.
const ValueKey<String> mcpAuthorizeDisabledKey = ValueKey(
  'mcp-authorize-disabled',
);

/// Key of the message that says the request is gone.
const ValueKey<String> mcpAuthorizeExpiredKey = ValueKey(
  'mcp-authorize-expired',
);

/// Key of the panel shown after the decision.
const ValueKey<String> mcpAuthorizeDoneKey = ValueKey('mcp-authorize-done');

/// Key of the button that opens the redirect link again.
const ValueKey<String> mcpAuthorizeOpenAppKey = ValueKey(
  'mcp-authorize-open-app',
);

/// Key of the choice of household [id].
ValueKey<String> mcpAuthorizeHouseholdKey(String id) =>
    ValueKey('mcp-authorize-household-$id');

/// S43, the page claude.ai (or another AI app) sends the user to, at
/// `/connect-ai?request=<id>` (Story 14.5, FR-58): the app's self-declared
/// name, the domain the browser goes back to, the household to connect, the
/// permissions (read, propose) and "Cho phép" / "Từ chối".
///
/// - A household whose AI connections are off blocks "Cho phép" and says why;
///   a member who has not given the `mcp` consent gives it first.
/// - The server gives the address to go back to (`redirect_uri` with a code,
///   or `error=access_denied`); the page opens it and keeps an "Mở ứng dụng
///   AI" button in case the browser did not.
/// - An expired or used request says so.
///
/// Sign-in comes first: the router keeps the request ID through sign-in and
/// consent. No top bar, like S4.
class McpAuthorizeScreen extends ConsumerStatefulWidget {
  /// Creates S43 for the OAuth request [requestId]; `null` when the link has
  /// none.
  const new({super.key, this.requestId});

  /// The request ID from the link.
  final String? requestId;

  @override
  ConsumerState<McpAuthorizeScreen> createState() => _McpAuthorizeScreenState();
}

class _McpAuthorizeScreenState extends ConsumerState<McpAuthorizeScreen> {
  String? _householdId;
  bool _busy = false;
  Failure? _failure;
  ({Uri url, bool allowed})? _done;

  @override
  void initState() {
    super.initState();
    // The pending request is taken now: it must not pull the user back here
    // after they leave.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(pendingMcpRequestProvider.notifier).clear();
    });
  }

  Future<void> _decide({
    required String requestId,
    required String householdId,
    required bool allow,
  }) async {
    final repository = ref.read(aiConnectionsRepositoryProvider);
    if (allow && !await _consentGiven(repository)) return;
    if (!mounted) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    final result = await repository.decideAuthorization(
      requestId,
      householdId: householdId,
      allow: allow,
    );
    if (!mounted) return;
    switch (result) {
      case Err(:final error):
        setState(() {
          _busy = false;
          _failure = error;
        });
      case Ok(:final value):
        setState(() {
          _busy = false;
          _done = (url: value, allowed: allow);
        });
        unawaited(_open(value));
    }
  }

  /// Asks for the `mcp` consent when the member has not given it yet, and
  /// records it. `false` when they refused or it could not be recorded.
  Future<bool> _consentGiven(AiConnectionsRepository repository) async {
    final consent = ref.read(consentStateProvider).value;
    if (consent == null || consent.mcpAccepted) return true;
    final locale = Localizations.localeOf(context).languageCode;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (_) => const AiConnectionsConsentDialog(),
    );
    if (agreed != true || !mounted) return false;
    final recorded = await repository.recordConsent(
      policyVersion: consent.policy.version,
      locale: locale,
    );
    if (!mounted) return false;
    if (recorded case Err(:final error)) {
      setState(() => _failure = error);
      return false;
    }
    return true;
  }

  Future<void> _open(Uri url) async {
    try {
      await ref.read(linkOpenerProvider)(url);
    } on Object {
      // The "Mở ứng dụng AI" button stays for another try.
    }
  }

  void _goHome() => context.go(AppRoutes.home);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    // Watched, so the consent is known before the first tap.
    ref.watch(consentStateProvider);
    final requestId = widget.requestId;
    final done = _done;
    final Widget content;
    if (requestId == null) {
      content = _Message(
        l10n.mcpAuthorizeExpired,
        key: mcpAuthorizeExpiredKey,
        onHome: _goHome,
      );
    } else if (done != null) {
      content = _Done(
        allowed: done.allowed,
        onOpen: () => unawaited(_open(done.url)),
        onHome: _goHome,
      );
    } else {
      final request = ref.watch(mcpAuthorizationRequestProvider(requestId));
      content = request.when(
        loading: () => Text(
          l10n.mcpAuthorizeLoading,
          style: AppTypography.bodyLg.copyWith(color: colors.onSurfaceVariant),
        ),
        error: (_, _) => _loadError(const SyncRejectedFailure(), requestId),
        data: (result) => switch (result) {
          Err(error: NotFoundFailure()) => _Message(
            l10n.mcpAuthorizeExpired,
            key: mcpAuthorizeExpiredKey,
            onHome: _goHome,
          ),
          Err(:final error) => _loadError(error, requestId),
          Ok(:final value) => _Request(
            requestId: requestId,
            request: value,
            householdId: _householdId,
            busy: _busy,
            failure: _failure,
            onHousehold: (id) => setState(() {
              _householdId = id;
              _failure = null;
            }),
            onDecide: _decide,
          ),
        },
      );
    }
    return AuthPage(
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.mcpAuthorizeTitle,
            style: AppTypography.headlineMd.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        content,
      ],
    );
  }

  Widget _loadError(Failure failure, String requestId) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          failureMessage(l10n, failure),
          key: const ValueKey('mcp-authorize-load-error'),
        ),
        TextButton(
          onPressed: () =>
              ref.invalidate(mcpAuthorizationRequestProvider(requestId)),
          child: Text(l10n.aiConnectionsRetry),
        ),
      ],
    );
  }
}

/// The request itself: who asks, where the browser goes back to, the
/// household picker, the permissions, the warning and the two buttons.
class _Request extends ConsumerWidget {
  const new({
    required this.requestId,
    required this.request,
    required this.householdId,
    required this.busy,
    required this.failure,
    required this.onHousehold,
    required this.onDecide,
  });

  final String requestId;
  final McpAuthorizationRequest request;
  final String? householdId;
  final bool busy;
  final Failure? failure;
  final ValueChanged<String> onHousehold;
  final Future<void> Function({
    required String requestId,
    required String householdId,
    required bool allow,
  })
  onDecide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final choices = ref.watch(householdChoicesProvider);
    final list = choices.value;
    if (list == null) {
      return Text(
        l10n.mcpAuthorizeLoading,
        style: AppTypography.bodyLg.copyWith(color: colors.onSurfaceVariant),
      );
    }
    if (list.isEmpty) {
      return Text(
        l10n.mcpAuthorizeNoHousehold,
        key: const ValueKey('mcp-authorize-no-household'),
        style: AppTypography.bodyLg.copyWith(color: colors.error),
      );
    }
    final selected = _selectedOf(list);
    final enabled = ref.watch(aiConnectionsEnabledProvider(selected.id)).value;
    final scopes = request.scopes.isEmpty ? McpScope.values : request.scopes;
    final canDecide = !busy;
    final canAllow = canDecide && enabled == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.mcpAuthorizeIntro(request.clientName),
          key: mcpAuthorizeIntroKey,
          style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        Text(
          l10n.mcpAuthorizeRedirect(request.redirectHost),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        Text(l10n.mcpAuthorizeHouseholdLabel, style: AppTypography.labelLg),
        const SizedBox(height: AppSpacing.spaceSm),
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            for (final choice in list)
              ChoiceChip(
                key: mcpAuthorizeHouseholdKey(choice.id),
                label: Text(choice.name),
                selected: choice.id == selected.id,
                onSelected: canDecide ? (_) => onHousehold(choice.id) : null,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        Text(l10n.mcpAuthorizePermissionsHeading, style: AppTypography.labelLg),
        const SizedBox(height: AppSpacing.spaceSm),
        for (final scope in scopes)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spaceXs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Symbols.check_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(
                  child: Text(switch (scope) {
                    McpScope.read => l10n.mcpAuthorizeScopeRead,
                    McpScope.propose => l10n.mcpAuthorizeScopePropose,
                  }, style: AppTypography.bodyMd),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.spaceMd),
        Text(
          l10n.mcpAuthorizeWarning,
          style: AppTypography.bodyMd.copyWith(color: colors.error),
        ),
        if (enabled == false) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.mcpAuthorizeDisabled,
              key: mcpAuthorizeDisabledKey,
              style: AppTypography.bodyMd.copyWith(color: colors.error),
            ),
          ),
        ],
        if (failure case final failure?) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          Semantics(
            liveRegion: true,
            child: Text(
              _failureText(l10n, failure),
              key: const ValueKey('mcp-authorize-failure'),
              style: AppTypography.bodyMd.copyWith(color: colors.error),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.spaceLg),
        FilledButton(
          key: mcpAuthorizeAllowKey,
          onPressed: canAllow
              ? () => unawaited(
                  onDecide(
                    requestId: requestId,
                    householdId: selected.id,
                    allow: true,
                  ),
                )
              : null,
          child: Text(l10n.mcpAuthorizeAllow),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        TonalButton(
          key: mcpAuthorizeDenyKey,
          expand: true,
          onPressed: canDecide
              ? () => unawaited(
                  onDecide(
                    requestId: requestId,
                    householdId: selected.id,
                    allow: false,
                  ),
                )
              : null,
          child: Text(l10n.mcpAuthorizeDeny),
        ),
      ],
    );
  }

  /// The household picked, or the current one, or the first.
  HouseholdChoice _selectedOf(List<HouseholdChoice> list) {
    for (final choice in list) {
      if (choice.id == householdId) return choice;
    }
    for (final choice in list) {
      if (choice.isCurrent) return choice;
    }
    return list.first;
  }

  String _failureText(AppLocalizations l10n, Failure failure) =>
      switch (failure) {
        PermissionDeniedFailure() => l10n.mcpAuthorizeDisabled,
        NotFoundFailure() => l10n.mcpAuthorizeExpired,
        _ => failureMessage(l10n, failure),
      };
}

class _Message extends StatelessWidget {
  const new(this.text, {super.key, required this.onHome});

  final String text;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(text, style: AppTypography.bodyLg),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        TextButton(onPressed: onHome, child: Text(l10n.mcpAuthorizeGoHome)),
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const new({
    required this.allowed,
    required this.onOpen,
    required this.onHome,
  });

  final bool allowed;
  final VoidCallback onOpen;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: mcpAuthorizeDoneKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            allowed
                ? l10n.mcpAuthorizeDoneAllowed
                : l10n.mcpAuthorizeDoneDenied,
            style: AppTypography.bodyLg,
          ),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        FilledButton(
          key: mcpAuthorizeOpenAppKey,
          onPressed: onOpen,
          child: Text(l10n.mcpAuthorizeOpenApp),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        TextButton(onPressed: onHome, child: Text(l10n.mcpAuthorizeGoHome)),
      ],
    );
  }
}
