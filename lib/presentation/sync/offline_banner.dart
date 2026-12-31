import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/home_screen_hint/home_screen_hint_sheet.dart';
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
///
/// Its `warning` variant replaces it, online too, while
/// [staleSyncWarningProvider] warns (Safari on an iPhone, the oldest change
/// waiting for a day or more): a `warning` icon and "N Giao dịch chưa đồng
/// bộ hơn 1 ngày. Mở OurMoney khi có mạng để đồng bộ." on `error-container`
/// (`on-error-container`). In a Safari tab it adds "Safari có thể xoá dữ
/// liệu nếu 7 ngày không mở." and, inside the Navigator, "Thêm vào màn
/// hình chính", which opens S5. Not a live region either: it is never read
/// out on its own.
///
/// Online and without a warning, it offers a newer web build that is ready
/// ([webUpdateReadyProvider]): "Đã có bản mới" and "Cập nhật", which reloads
/// the page into it.
class OfflineBanner extends ConsumerWidget {
  /// Creates the banner.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warning = ref.watch(staleSyncWarningProvider);
    if (warning != null) return _StaleSyncWarning(warning);
    final offline = ref.watch(
      isOnlineProvider.select((online) => online.value == false),
    );
    if (!offline) {
      return ref.watch(webUpdateReadyProvider)
          ? const _UpdateNotice()
          : const SizedBox.shrink();
    }
    final colors = context.appColors;
    final label = AppLocalizations.of(context).offlineBanner;
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: _Band(
        background: colors.surfaceContainerHighest,
        icon: Icon(Symbols.cloud_off_rounded, color: colors.onSurface),
        child: Text(
          label,
          style: AppTypography.labelLg.copyWith(color: colors.onSurface),
        ),
      ),
    );
  }
}

/// The newer web build variant of the [OfflineBanner].
class _UpdateNotice extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return _Band(
      background: colors.surfaceContainerHighest,
      icon: Icon(Symbols.refresh_rounded, color: colors.onSurface),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.webUpdateReady,
              style: AppTypography.labelLg.copyWith(color: colors.onSurface),
            ),
          ),
          TextButton(
            key: const ValueKey('web-update-reload'),
            onPressed: () => unawaited(ref.read(appUpdateLauncherProvider)()),
            child: Text(l10n.webUpdateReload),
          ),
        ],
      ),
    );
  }
}

/// The `warning` variant of the [OfflineBanner].
class _StaleSyncWarning extends StatelessWidget {
  const new(this.warning);

  final StaleSyncWarning warning;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final style = AppTypography.labelLg.copyWith(
      color: colors.onErrorContainer,
    );
    // Outside the Navigator (the screens of a membership that ended) S5
    // cannot open, so there is no button there.
    final canOpenHint = Navigator.maybeOf(context, rootNavigator: true) != null;
    final message = warning.inTab
        ? '${l10n.staleSyncWarning(warning.count)} '
              '${l10n.staleSyncWarningInTab}'
        : l10n.staleSyncWarning(warning.count);
    return _Band(
      background: colors.errorContainer,
      icon: Icon(Symbols.warning_rounded, color: colors.onErrorContainer),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            container: true,
            label: message,
            excludeSemantics: true,
            child: Text(message, style: style),
          ),
          if (warning.inTab && canOpenHint)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: colors.onErrorContainer,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, AppSpacing.minTouchTarget),
                alignment: AlignmentDirectional.centerStart,
              ),
              onPressed: () => showHomeScreenHintSheet(context),
              child: Text(l10n.staleSyncAddToHomeScreen),
            ),
        ],
      ),
    );
  }
}

/// The frame of both variants: [icon] then [child] on [background], at
/// least [offlineBannerMinHeight] high.
class _Band extends StatelessWidget {
  const new({
    required this.background,
    required this.icon,
    required this.child,
  });

  final Color background;
  final Widget icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: background,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: offlineBannerMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.spaceSm,
          horizontal: AppSpacing.spaceMd,
        ),
        child: Row(
          children: [
            icon,
            const SizedBox(width: AppSpacing.spaceSm),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}
