import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the S7 icon (as DESIGN `empty-state` `iconSize`).
const double updateRequiredIconSize = 48;

/// S7 "Cần cập nhật OurMoney" (FR-36, UX-DR146): this build is below the
/// Remote Config `min_app_version` and can no longer be used.
///
/// Says so, shows this version and the lowest one allowed, and offers one
/// button: on Android it opens the app's Google Play page (with a line under
/// it when that fails), on web it reloads the page into the newest build
/// (with a reminder to close the app's other tabs, which keep the old build
/// running). No top bar and no way around it: `UpdateRequiredGate` shows it
/// instead of the whole app.
class UpdateRequiredScreen extends ConsumerStatefulWidget {
  /// Creates S7.
  const new({super.key});

  @override
  ConsumerState<UpdateRequiredScreen> createState() =>
      _UpdateRequiredScreenState();
}

class _UpdateRequiredScreenState extends ConsumerState<UpdateRequiredScreen> {
  bool _openFailed = false;

  Future<void> _update() async {
    final launch = ref.read(appUpdateLauncherProvider);
    bool started;
    try {
      started = await launch();
    } on Object {
      started = false;
    }
    if (!mounted) return;
    setState(() => _openFailed = !started);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final isWeb = ref.watch(isWebProvider);
    final running = ref.watch(runningAppVersionProvider);
    final minimum = ref.watch(
      currentFeatureFlagsProvider.select((values) => values.minAppVersion),
    );
    final secondary = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );

    // S7 lives outside the Navigator, so no route announces it: it scopes
    // and names its own, and screen readers hear the title when it replaces
    // the app.
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: l10n.updateRequiredTitle,
      child: AuthPage(
        children: [
          Icon(
            Symbols.system_update_rounded,
            size: updateRequiredIconSize,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          Semantics(
            header: true,
            child: Text(
              l10n.updateRequiredTitle,
              style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            l10n.updateRequiredBody,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            l10n.updateRequiredVersions('$running', '$minimum'),
            style: secondary,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.spaceLg),
          FilledButton(
            autofocus: true,
            onPressed: () => unawaited(_update()),
            child: Text(
              isWeb
                  ? l10n.updateRequiredActionWeb
                  : l10n.updateRequiredActionAndroid,
              textAlign: TextAlign.center,
            ),
          ),
          if (_openFailed && !isWeb) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            Semantics(
              liveRegion: true,
              child: FieldError(message: l10n.updateRequiredOpenFailed),
            ),
          ],
          if (isWeb) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            Text(
              l10n.updateRequiredWebTabsHint,
              style: secondary,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
