import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/consent/consent_screen.dart'
    show openPrivacyPolicy;
import 'package:our_money/presentation/nutrition/nutrition_actions.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the button "Đồng ý và bật".
const ValueKey<String> mealsConsentAcceptKey = ValueKey('meals-consent-accept');

/// Key of the button "Để sau".
const ValueKey<String> mealsConsentLaterKey = ValueKey('meals-consent-later');

/// Key of the line "Cần mạng để bật Ăn uống".
const ValueKey<String> mealsConsentOfflineKey = ValueKey(
  'meals-consent-offline',
);

/// The consent screen "Dữ liệu sức khoẻ của gia đình" (UX-DR525, FR-72,
/// CR-12), shown to the owner before Ăn uống is turned on the first time.
///
/// "Đồng ý và bật" records the `nutrition` consent and turns the module on,
/// then goes back; it needs the network. "Để sau" goes back with the module
/// still off.
class NutritionConsentScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => FullScreenPage(
    title: AppLocalizations.of(context).mealsConsentTitle,
    child: const NutritionConsentBody(),
  );
}

/// The content of the consent screen.
class NutritionConsentBody extends ConsumerStatefulWidget {
  /// Creates the content.
  const new({super.key});

  @override
  ConsumerState<NutritionConsentBody> createState() =>
      _NutritionConsentBodyState();
}

class _NutritionConsentBodyState extends ConsumerState<NutritionConsentBody> {
  bool _busy = false;

  Future<void> _accept() async {
    setState(() => _busy = true);
    final done = await enableMeals(context, ref);
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final offline = ref.watch(
      isOnlineProvider.select((online) => online.value == false),
    );
    final ready =
        ref.watch(
          consentStateProvider.select((state) => state.value != null),
        ) &&
        !offline &&
        !_busy;
    final heading = AppTypography.labelLg.copyWith(color: colors.onSurface);
    final body = AppTypography.bodyMd.copyWith(color: colors.onSurface);
    Widget section(String title, String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: heading)),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(text, style: body),
        ],
      ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.spaceMd),
          children: [
            Text(
              l10n.mealsConsentIntro,
              style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: AppSpacing.spaceLg),
            section(l10n.mealsConsentDataTitle, l10n.mealsConsentDataBody),
            section(
              l10n.mealsConsentVisibilityTitle,
              l10n.mealsConsentVisibilityBody,
            ),
            section(
              l10n.mealsConsentSubjectsTitle,
              l10n.mealsConsentSubjectsBody,
            ),
            section(
              l10n.mealsConsentRemovalTitle,
              l10n.mealsConsentRemovalBody,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: MergeSemantics(
                child: Semantics(
                  link: true,
                  child: TextButton.icon(
                    onPressed: () => unawaited(openPrivacyPolicy(context, ref)),
                    icon: const Icon(Symbols.open_in_new_rounded),
                    label: Text(l10n.mealsConsentPrivacy),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            if (offline)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
                child: Text(
                  l10n.mealsNeedsNetwork,
                  key: mealsConsentOfflineKey,
                  style: AppTypography.bodyMd.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            FilledButton(
              key: mealsConsentAcceptKey,
              onPressed: ready ? () => unawaited(_accept()) : null,
              child: Text(l10n.mealsConsentAccept),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            TextButton(
              key: mealsConsentLaterKey,
              onPressed: _busy ? null : context.pop,
              child: Text(l10n.mealsConsentLater),
            ),
          ],
        ),
      ),
    );
  }
}
