import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/gold/price_freshness.dart'
    show priceTimeText;
import 'package:our_money/presentation/household/price_update_sheet.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the strip of new market prices on S24.
const ValueKey<String> priceStripKey = ValueKey('price-strip');

/// Key of its "Xem" button.
const ValueKey<String> priceStripViewKey = ValueKey('price-strip-view');

/// Key of its "Để sau" button.
const ValueKey<String> priceStripLaterKey = ValueKey('price-strip-later');

/// The strip under the net-worth row of S24 (Story 16.4): "Có giá mới cho N
/// mục · cập nhật 10:15 08/12" with "Xem" (opens S53) and "Để sau" (hides it
/// until a newer snapshot). Only the owner sees it, and not while auto-apply
/// is on, when nothing can be applied, or after "Để sau". It is a polite live
/// region, so a screen reader announces it when it appears.
class PriceStrip extends ConsumerWidget {
  /// Creates the strip.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(priceStripCountProvider);
    if (count == 0) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final updatedAt = ref.watch(
      marketSnapshotProvider.select((snapshot) => snapshot.value?.updatedAt),
    );
    final time = priceTimeText(updatedAt ?? ref.watch(appClockProvider)());
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: DecoratedBox(
          key: priceStripKey,
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: const BorderRadius.all(
              Radius.circular(AppRadius.base),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceSm),
            child: Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceXs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  l10n.priceStripText(count, time),
                  style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
                ),
                TonalButton(
                  key: priceStripViewKey,
                  onPressed: () => unawaited(showPriceUpdateSheet(context)),
                  child: Text(l10n.priceStripView),
                ),
                TextButton(
                  key: priceStripLaterKey,
                  onPressed: () => ref
                      .read(priceStripDismissedProvider.notifier)
                      .dismiss(updatedAt),
                  child: Text(l10n.priceStripLater),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
