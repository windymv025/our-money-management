import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/admin_stats.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_providers.dart';
import 'package:our_money/presentation/admin/admin_stat_tile.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the overview page.
const Key adminOverviewPageKey = ValueKey('admin-page-overview');

/// Key of the "no figures yet" empty state.
const Key adminStatsEmptyKey = ValueKey('admin-stats-empty');

/// Key of the error message.
const Key adminStatsFailedKey = ValueKey('admin-stats-failed');

/// Key of "Thử lại" on the error message.
const Key adminStatsRetryKey = ValueKey('admin-stats-retry');

/// Key of the line "Số liệu đến hết ngày …".
const Key adminUpdatedKey = ValueKey('admin-updated');

/// Key of the tile [id] (`users`, `households`, `signups`, `dau`, `wau`,
/// `mau`, `stickiness`, `recorders`).
Key adminTileKey(String id) => ValueKey('admin-tile-$id');

/// Key of the chart frame of new users.
const Key adminChartKey = ValueKey('admin-chart');

/// Key of the painted bars of the chart.
const Key adminChartBarsKey = ValueKey('admin-chart-bars');

/// Key of the table form of the chart.
const Key adminChartTableKey = ValueKey('admin-chart-table');

/// Key of "Xem dạng bảng" / "Xem dạng biểu đồ".
const Key adminChartToggleKey = ValueKey('admin-chart-toggle');

/// Key of the group card [id] (`frequency`, `recording`, `platforms`,
/// `premium`).
Key adminGroupKey(String id) => ValueKey('admin-group-$id');

/// Key of the card "Thời lượng sử dụng".
const Key adminDurationCardKey = ValueKey('admin-duration-card');

/// Key of the button that opens Google Analytics.
const Key adminDurationOpenKey = ValueKey('admin-duration-open');

/// Height of the painted bars of the chart.
const double adminChartHeight = 120;

/// S56, "Tổng quan" (Story 18.4, FR-71, UX-DR477): the figures of the
/// nightly job, read through `adminGetStats`. From the top: the line "Số liệu
/// đến hết ngày …", the `admin-stat-tile` grid (2 columns on compact windows,
/// 4 on expanded), the `chart-frame` of new users in 30 days with its table
/// form, the groups of users and Premium sources, and the card that links to
/// Google Analytics. No figures yet gives an `empty-state`.
class AdminOverviewPage extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final stats = ref.watch(adminStatsProvider);
    final body = switch (stats) {
      AsyncData(value: Ok(:final value)) =>
        value.isEmpty
            ? EmptyState(
                key: adminStatsEmptyKey,
                icon: Symbols.dashboard_rounded,
                title: l10n.adminStatsEmptyTitle,
                body: l10n.adminStatsEmptyBody,
              )
            : _OverviewContent(stats: value),
      AsyncData() || AsyncError() => _StatsFailed(
        onRetry: () => ref.invalidate(adminStatsProvider),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
    return KeyedSubtree(key: adminOverviewPageKey, child: body);
  }
}

class _StatsFailed extends StatelessWidget {
  const new({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      key: adminStatsFailedKey,
      icon: Symbols.error_rounded,
      title: l10n.adminStatsFailed,
      body: '',
      action: TextButton(
        key: adminStatsRetryKey,
        onPressed: onRetry,
        child: Text(l10n.authTryAgain),
      ),
    );
  }
}

/// The figures once the job has written at least one day.
class _OverviewContent extends ConsumerWidget {
  const new({required this.stats});

  final AdminStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final latest = stats.latest!;
    final expanded =
        WindowClass.fromWidth(MediaQuery.sizeOf(context).width) ==
        WindowClass.expanded;
    final columns = expanded ? 4 : 2;
    String count(int value) => formatAdminCount(value, language);

    final tiles = <Widget>[
      AdminStatTile(
        key: adminTileKey('users'),
        label: l10n.adminTileUsers,
        value: count(latest.usersTotal),
      ),
      AdminStatTile(
        key: adminTileKey('households'),
        label: l10n.adminTileHouseholds,
        value: count(latest.householdsTotal),
      ),
      AdminStatTile(
        key: adminTileKey('signups'),
        label: l10n.adminTileSignups,
        value: count(latest.signups),
      ),
      AdminStatTile(
        key: adminTileKey('dau'),
        label: l10n.adminTileDau,
        value: count(latest.dau),
        caption: l10n.adminTileDauCaption,
      ),
      AdminStatTile(
        key: adminTileKey('wau'),
        label: l10n.adminTileWau,
        value: count(latest.wau),
        caption: l10n.adminTileWauCaption,
      ),
      AdminStatTile(
        key: adminTileKey('mau'),
        label: l10n.adminTileMau,
        value: count(latest.mau),
        caption: l10n.adminTileMauCaption,
      ),
      AdminStatTile(
        key: adminTileKey('stickiness'),
        label: l10n.adminTileStickiness,
        value: formatAdminPercent(latest.stickiness, language),
        caption: l10n.adminTileStickinessCaption,
      ),
      AdminStatTile(
        key: adminTileKey('recorders'),
        label: l10n.adminTileRecorders,
        value: count(latest.recordersDau),
      ),
    ];

    List<_GroupRow> bucketRows(AdminBuckets buckets) => [
      _GroupRow(l10n.adminBucketOne, count(buckets.oneDay)),
      _GroupRow(l10n.adminBucketTwoToSeven, count(buckets.twoToSeven)),
      _GroupRow(l10n.adminBucketEightToTwenty, count(buckets.eightToTwenty)),
      _GroupRow(l10n.adminBucketTwentyOnePlus, count(buckets.twentyOnePlus)),
    ];
    final groups = <Widget>[
      _GroupCard(
        key: adminGroupKey('frequency'),
        title: l10n.adminGroupFrequency,
        rows: bucketRows(latest.frequencyBuckets),
      ),
      _GroupCard(
        key: adminGroupKey('recording'),
        title: l10n.adminGroupRecording,
        rows: bucketRows(latest.recordingBuckets),
      ),
      _GroupCard(
        key: adminGroupKey('platforms'),
        title: l10n.adminGroupPlatforms,
        rows: [
          _GroupRow(l10n.adminPlatformAndroid, count(latest.androidUsers)),
          _GroupRow(l10n.adminPlatformWeb, count(latest.webUsers)),
          _GroupRow(l10n.adminPlatformIos, count(latest.iosUsers)),
        ],
      ),
      _GroupCard(
        key: adminGroupKey('premium'),
        title: l10n.adminGroupPremium,
        rows: [
          _GroupRow(l10n.adminSourceStore, count(latest.premiumStore)),
          _GroupRow(l10n.adminSourceGrant, count(latest.premiumGrant)),
          _GroupRow(l10n.adminSourcePromo, count(latest.premiumPromo)),
        ],
      ),
    ];

    final dayParts = latest.day.split('-').map(int.parse).toList();
    final updated = l10n.adminOverviewUpdated(
      formatDay(dayParts[0], dayParts[1], dayParts[2], language),
    );
    final margin = expanded ? AppSpacing.marginDesktop : AppSpacing.margin;
    return SingleChildScrollView(
      padding: EdgeInsets.all(margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            updated,
            key: adminUpdatedKey,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          _Grid(columns: columns, children: tiles),
          const SizedBox(height: AppSpacing.spaceMd),
          _NewUsersChart(stats: stats, language: language),
          const SizedBox(height: AppSpacing.spaceMd),
          _Grid(columns: expanded ? 2 : 1, children: groups),
          const SizedBox(height: AppSpacing.spaceMd),
          const _DurationCard(),
        ],
      ),
    );
  }
}

/// [children] in rows of [columns] of the same width, the tiles of a row as
/// tall as the tallest, so large text never overflows a tile.
class _Grid extends StatelessWidget {
  const new({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var start = 0; start < children.length; start += columns) {
      final slice = children.sublist(
        start,
        start + columns > children.length ? children.length : start + columns,
      );
      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: AppSpacing.gutter));
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < columns; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.gutter),
                Expanded(
                  child: i < slice.length ? slice[i] : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

/// One row of a [_GroupCard].
class _GroupRow {
  const new(this.label, this.value);

  final String label;
  final String value;
}

/// A titled list of figures on a tile background.
class _GroupCard extends StatelessWidget {
  const new({super.key, required this.title, required this.rows});

  final String title;
  final List<_GroupRow> rows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: AppTypography.labelLg.copyWith(color: colors.onSurface),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            for (final row in rows)
              Semantics(
                container: true,
                label: l10n.reportsRowSpoken(row.label, row.value),
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.spaceXs,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          row.label,
                          style: AppTypography.bodyMd.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Text(
                        row.value,
                        style: AppTypography.bodyMd.copyWith(
                          color: colors.onSurface,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The `chart-frame` of the new users of the last 30 days, with its text
/// summary and its table form. The chart is left out of the screen reader
/// tree; the summary and the table hold the same figures.
class _NewUsersChart extends StatefulWidget {
  const new({required this.stats, required this.language});

  final AdminStats stats;
  final AppLanguage language;

  @override
  State<_NewUsersChart> createState() => _NewUsersChartState();
}

class _NewUsersChartState extends State<_NewUsersChart> {
  bool _table = false;

  /// The 30 days ending on the newest day of the stats, oldest first, each
  /// with its sign-ups (0 for a day without figures).
  List<({String day, int signups})> _points() {
    final bySignups = {
      for (final day in widget.stats.days) day.day: day.signups,
    };
    final end = _parse(widget.stats.latest!.day);
    return [
      for (var i = adminChartDays - 1; i >= 0; i--)
        () {
          final day = _format(end.subtract(Duration(days: i)));
          return (day: day, signups: bySignups[day] ?? 0);
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = widget.language;
    final points = _points();
    final total = points.fold<int>(0, (sum, point) => sum + point.signups);
    final summary = total == 0
        ? l10n.adminChartSummaryNone
        : l10n.adminChartSummary(formatAdminCount(total, language));
    String shortDay(String day) {
      final parts = day.split('-').map(int.parse).toList();
      return formatDayMonth(parts[1], parts[2], language);
    }

    String fullDay(String day) {
      final parts = day.split('-').map(int.parse).toList();
      return formatDay(parts[0], parts[1], parts[2], language);
    }

    return DecoratedBox(
      key: adminChartKey,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: context.appElevation.level1,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.adminChartTitle,
                style: AppTypography.labelLg.copyWith(color: colors.onSurface),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                summary,
                style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSmMd),
            if (_table)
              Column(
                key: adminChartTableKey,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExcludeSemantics(
                    child: _TableRow(
                      left: l10n.adminTableDay,
                      right: l10n.adminTableSignups,
                      style: AppTypography.labelMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Divider(
                    height: AppSpacing.spaceXs,
                    color: colors.outlineVariant,
                  ),
                  for (final point in points.reversed)
                    Semantics(
                      container: true,
                      label: l10n.reportsRowSpoken(
                        fullDay(point.day),
                        formatAdminCount(point.signups, language),
                      ),
                      excludeSemantics: true,
                      child: _TableRow(
                        key: ValueKey('admin-chart-row-${point.day}'),
                        left: fullDay(point.day),
                        right: formatAdminCount(point.signups, language),
                        style: AppTypography.bodyMd.copyWith(
                          color: colors.onSurface,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              )
            else
              ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      key: adminChartBarsKey,
                      height: adminChartHeight,
                      width: double.infinity,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _BarsPainter(
                            values: [for (final p in points) p.signups],
                            barColor: colors.primary,
                            baselineColor: colors.outlineVariant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceXs),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          shortDay(points.first.day),
                          style: AppTypography.bodySm.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          shortDay(points.last.day),
                          style: AppTypography.bodySm.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.spaceXs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: adminChartToggleKey,
                onPressed: () => setState(() => _table = !_table),
                icon: Icon(
                  _table
                      ? Symbols.bar_chart_rounded
                      : Symbols.table_chart_rounded,
                ),
                label: Text(
                  _table ? l10n.reportsShowChart : l10n.reportsShowTable,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TableRow extends StatelessWidget {
  const new({
    super.key,
    required this.left,
    required this.right,
    required this.style,
  });

  final String left;
  final String right;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 3, child: Text(left, style: style)),
        const SizedBox(width: AppSpacing.spaceXs),
        Expanded(
          flex: 2,
          child: Text(right, textAlign: TextAlign.end, style: style),
        ),
      ],
    ),
  );
}

/// Paints one bar a day, as tall as its share of the highest value.
class _BarsPainter extends CustomPainter {
  const new({
    required this.values,
    required this.barColor,
    required this.baselineColor,
  });

  final List<int> values;
  final Color barColor;
  final Color baselineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final peak = values.fold<int>(1, (max, value) => value > max ? value : max);
    final slot = size.width / values.length;
    final barWidth = slot * 0.6;
    final paint = Paint()..color = barColor;
    for (final (index, value) in values.indexed) {
      if (value == 0) continue;
      final height = (size.height - 2) * value / peak;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            index * slot + (slot - barWidth) / 2,
            size.height - 1 - height,
            barWidth,
            height,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
    }
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      Paint()
        ..color = baselineColor
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.barColor != barColor ||
      old.baselineColor != baselineColor ||
      old.values.length != values.length ||
      old.values.indexed.any((entry) => values[entry.$1] != entry.$2);
}

/// The card "Thời lượng sử dụng": one sentence and a link to Google
/// Analytics, which opens in a new tab. The app measures no session time
/// itself (AD-17, AD-34).
class _DurationCard extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return DecoratedBox(
      key: adminDurationCardKey,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.adminDurationTitle,
                style: AppTypography.labelLg.copyWith(color: colors.onSurface),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              l10n.adminDurationBody,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            TextButton.icon(
              key: adminDurationOpenKey,
              onPressed: () => unawaited(
                ref.read(linkOpenerProvider)(ref.read(ga4LinkProvider)),
              ),
              icon: const Icon(Symbols.open_in_new_rounded),
              label: Text(l10n.adminDurationOpen),
            ),
          ],
        ),
      ),
    );
  }
}

DateTime _parse(String day) {
  final parts = day.split('-').map(int.parse).toList();
  return DateTime.utc(parts[0], parts[1], parts[2]);
}

String _format(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// [value] with thousands separators of [language]: `1.234` in Vietnamese,
/// `1,234` in English.
String formatAdminCount(int value, AppLanguage language) {
  final digits = value.abs().toString();
  final separator = language == AppLanguage.vi ? '.' : ',';
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(separator);
    buffer.write(digits[i]);
  }
  return value < 0 ? '-$buffer' : '$buffer';
}

/// [fraction] (0 to 1) as a percentage with one decimal, in the decimal mark
/// of [language]: `25,0%` or `25.0%`.
String formatAdminPercent(double fraction, AppLanguage language) {
  final text = (fraction * 100).toStringAsFixed(1);
  return '${language == AppLanguage.vi ? text.replaceFirst('.', ',') : text}%';
}
