import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Minimum height of the [OfflineBanner] (DESIGN `offline-banner`
/// `minHeight`).
const double offlineBannerMinHeight = 40;

/// DESIGN `offline-banner`: a `cloud_off` icon and "Offline · sẽ đồng bộ
/// khi có mạng" (`label-lg`, `on-surface`) on `surface-container-highest`,
/// the full width of its frame, while [isOnlineProvider] says the device
/// is offline; nothing otherwise (online, or not known yet).
///
/// Neutral, never amber, and it blocks nothing: the app keeps working on
/// the data kept on the device. Placed under the top app bar, or at the top
/// of the content where there is none. Screen readers find it as one
/// labelled node; the change itself is announced once by
/// `ConnectivityAnnouncer`, so it is not a live region.
class OfflineBanner extends ConsumerWidget {
  /// Creates the banner.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(
      isOnlineProvider.select((online) => online.value == false),
    );
    if (!offline) return const SizedBox.shrink();
    final colors = context.appColors;
    final label = AppLocalizations.of(context).offlineBanner;
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: ColoredBox(
        color: colors.surfaceContainerHighest,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: offlineBannerMinHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.spaceSm,
              horizontal: AppSpacing.spaceMd,
            ),
            child: Row(
              children: [
                Icon(Icons.cloud_off, color: colors.onSurface),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.labelLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
