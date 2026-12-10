import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/announcement_location.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// DESIGN `announcement-banner` `minHeight`.
const double announcementBannerMinHeight = 72;

/// DESIGN `announcement-banner` `iconSize` and `closeIconSize`.
const double announcementBannerIconSize = 24;

/// The announcement banner on Home (`announcement-banner`, Story 12.9,
/// FR-61): a flat card below the Period card, with the `campaign` icon, the
/// title, the body, an optional button and a ✕ "Ẩn thông báo". It shows what
/// [announcementToShowNowProvider] says and nothing else: no banner is the
/// default, a wrong Remote Config value included.
///
/// The text is plain text and wraps at any text size. A screen reader hears
/// one region, "Thông báo từ OurMoney. (tiêu đề). (nội dung)", then the
/// button by its label, then the ✕; it is not a live region. ✕ hides it on
/// this device and moves the focus on to "Ghi nhanh"; the button opens its
/// route through [allowedAnnouncementLocation] and leaves the banner. It
/// is worked out again when the app comes back to the foreground, so an
/// expired banner goes. Events (shown once per ID per session, hidden,
/// button) carry only the ID.
class AnnouncementBanner extends ConsumerStatefulWidget {
  /// Creates the banner.
  const new({super.key});

  @override
  ConsumerState<AnnouncementBanner> createState() => _AnnouncementBannerState();
}

class _AnnouncementBannerState extends ConsumerState<AnnouncementBanner>
    with WidgetsBindingObserver {
  String? _loggedId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(announcementToShowNowProvider);
    }
  }

  void _logShown(String id) {
    if (_loggedId == id) return;
    _loggedId = id;
    unawaited(ref.read(announcementTrackerProvider).bannerShown(id));
  }

  void _dismiss(Announcement announcement) {
    unawaited(
      ref.read(announcementTrackerProvider).bannerDismissed(announcement.id),
    );
    // The focus is on the ✕ that is about to go: take it on to the next
    // section.
    FocusScope.of(context).nextFocus();
    unawaited(
      ref
          .read(dismissedAnnouncementsProvider.notifier)
          .dismiss(announcement.id),
    );
  }

  void _open(Announcement announcement) {
    unawaited(ref.read(announcementTrackerProvider).ctaTapped(announcement.id));
    context.go(allowedAnnouncementLocation(announcement.route));
  }

  @override
  Widget build(BuildContext context) {
    final announcement = ref.watch(announcementToShowNowProvider);
    if (announcement == null) return const SizedBox.shrink();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _logShown(announcement.id);
    });
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final label = announcement.ctaLabel;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spaceMd),
      child: Container(
        key: const ValueKey('announcement-banner'),
        constraints: const BoxConstraints(
          minHeight: announcementBannerMinHeight,
        ),
        padding: const EdgeInsetsDirectional.only(
          start: AppSpacing.spaceMd,
          top: AppSpacing.spaceSmMd,
          bottom: AppSpacing.spaceSmMd,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.md),
          // 1 logical pixel, DESIGN `borderWidth`.
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
              child: ExcludeSemantics(
                child: Icon(
                  Symbols.campaign_rounded,
                  color: colors.primary,
                  size: announcementBannerIconSize,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            Expanded(
              child: Column(
                children: [
                  Semantics(
                    container: true,
                    label: l10n.announcementBannerSemantics(
                      announcement.title,
                      announcement.body,
                    ),
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          announcement.title,
                          style: AppTypography.labelLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spaceXs),
                        Text(
                          announcement.body,
                          style: AppTypography.bodyMd.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (label != null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        key: const ValueKey('announcement-banner-cta'),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(
                            AppSpacing.minTouchTarget,
                            AppSpacing.minTouchTarget,
                          ),
                          alignment: AlignmentDirectional.centerStart,
                        ),
                        onPressed: () => _open(announcement),
                        child: Text(label),
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              key: const ValueKey('announcement-banner-dismiss'),
              tooltip: l10n.announcementDismiss,
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              onPressed: () => _dismiss(announcement),
              icon: Icon(
                Symbols.close_rounded,
                color: colors.onSurfaceVariant,
                size: announcementBannerIconSize,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
