import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/import_export/export_files.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/import_export/export_controller.dart';
import 'package:our_money/presentation/import_export/export_range_text.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Which days the export sheet exports.
enum ExportRangeChoice {
  /// The range shown on the screen the sheet opened from.
  viewed,

  /// Every day.
  all,

  /// Days chosen with the date range picker.
  custom,
}

/// Opens the export sheet (S19) over the whole app, with [viewedRange] as
/// "Kỳ đang xem": the range of the reports, or of the book. [withJson]
/// offers the JSON format too: only from Settings › Dữ liệu (Story 5.2).
Future<void> showExportSheet(
  BuildContext context, {
  required DayRange viewedRange,
  bool withJson = false,
}) => showAppModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: pickerSheetConstraintsOf(context),
  builder: (_) => ExportSheet(viewedRange: viewedRange, withJson: withJson),
);

/// S19, "Xuất" (Story 5.1, DESIGN `bottom-sheet`): "Định dạng" Excel
/// (.xlsx) (the default) or CSV, "Khoảng" Kỳ đang xem (the default, with
/// [viewedRange] under it), Toàn bộ dữ liệu or Tuỳ chọn (the date range
/// picker; closing it keeps the choice before), each choice checked, and
/// one main button that says what it does: "Xuất Excel · 05/11 –
/// 04/12/2026".
///
/// With [withJson] (from Settings only, Story 5.2) "Định dạng" also offers
/// JSON, after CSV: it always exports all data, so "Khoảng" hides while it
/// is chosen and the button reads "Xuất JSON · Toàn bộ dữ liệu"; choosing
/// Excel or CSV again shows the range chosen before.
///
/// - While the file is made: "Đang tạo file…" with a progress bar instead
///   of the button, and the choices locked.
/// - When it fails: "Không tạo được file" and "Thử lại", which runs the
///   same export again.
/// - Once the files are shared or downloaded (the share sheet closed
///   without sharing too), the sheet closes.
///
/// Every role can export, viewers too.
class ExportSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key, required this.viewedRange, this.withJson = false});

  /// The range of the screen the sheet opened from.
  final DayRange viewedRange;

  /// Whether "Định dạng" offers JSON (only from Settings).
  final bool withJson;

  @override
  ConsumerState<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends ConsumerState<ExportSheet> {
  ExportFormat _format = ExportFormat.xlsx;
  ExportRangeChoice _choice = ExportRangeChoice.viewed;
  DayRange? _custom;

  /// The export that ran last, run again by "Thử lại".
  ExportRequest? _last;

  /// The days the main button exports: every day for JSON, whatever the
  /// range chosen (kept for Excel and CSV).
  DayRange? get _range => _format == ExportFormat.json
      ? null
      : switch (_choice) {
          ExportRangeChoice.viewed => widget.viewedRange,
          ExportRangeChoice.all => null,
          ExportRangeChoice.custom => _custom,
        };

  bool get _working =>
      ref.read(exportControllerProvider) == ExportStatus.working;

  void _change(VoidCallback change) {
    if (_working) return;
    ref.read(exportControllerProvider.notifier).reset();
    setState(change);
  }

  Future<void> _chooseCustom() async {
    if (_working) return;
    final picked = await pickDayRange(
      context,
      initial: _custom ?? widget.viewedRange,
      today: ref.read(appTodayProvider),
    );
    if (picked == null || !mounted) return;
    _change(() {
      _custom = picked;
      _choice = ExportRangeChoice.custom;
    });
  }

  Future<void> _run(ExportRequest request) async {
    _last = request;
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final shared = await ref
        .read(exportControllerProvider.notifier)
        .run(request, l10n);
    if (shared && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final status = ref.watch(exportControllerProvider);
    final working = status == ExportStatus.working;
    final colors = context.appColors;
    final rangeText = exportRangeText(l10n, language, _range);
    final custom = _custom;
    return PickerSheetFrame(
      title: l10n.exportTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IgnorePointer(
            ignoring: working,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _GroupLabel(l10n.exportFormatHeading),
                for (final (format, label) in [
                  (ExportFormat.xlsx, l10n.exportFormatXlsx),
                  (ExportFormat.csv, l10n.exportFormatCsv),
                  if (widget.withJson)
                    (ExportFormat.json, l10n.exportFormatJson),
                ])
                  SettingsChoiceRow(
                    key: ValueKey('export-format-${format.name}'),
                    label: label,
                    selected: _format == format,
                    onSelected: () => _change(() => _format = format),
                  ),
                if (_format != ExportFormat.json) ...[
                  _GroupLabel(l10n.exportRangeHeading),
                  SettingsChoiceRow(
                    key: const ValueKey('export-range-viewed'),
                    label: l10n.exportRangeViewed,
                    subtitle: bookRangeText(l10n, language, widget.viewedRange),
                    selected: _choice == ExportRangeChoice.viewed,
                    onSelected: () =>
                        _change(() => _choice = ExportRangeChoice.viewed),
                  ),
                  SettingsChoiceRow(
                    key: const ValueKey('export-range-all'),
                    label: l10n.exportRangeAll,
                    selected: _choice == ExportRangeChoice.all,
                    onSelected: () =>
                        _change(() => _choice = ExportRangeChoice.all),
                  ),
                  SettingsChoiceRow(
                    key: const ValueKey('export-range-custom'),
                    label: l10n.exportRangeCustom,
                    subtitle:
                        custom == null || _choice != ExportRangeChoice.custom
                        ? null
                        : bookRangeText(l10n, language, custom),
                    selected: _choice == ExportRangeChoice.custom,
                    onSelected: () => unawaited(_chooseCustom()),
                    onReselected: () => unawaited(_chooseCustom()),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          switch (status) {
            ExportStatus.working => Semantics(
              liveRegion: true,
              child: Column(
                key: const ValueKey('export-working'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LinearProgressIndicator(),
                  const SizedBox(height: AppSpacing.spaceSm),
                  Text(
                    l10n.exportWorking,
                    style: AppTypography.bodyMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            ExportStatus.failed => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.exportFailed,
                    key: const ValueKey('export-failed'),
                    style: AppTypography.bodyMd.copyWith(color: colors.error),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                FilledButton(
                  key: const ValueKey('export-retry'),
                  onPressed: () => unawaited(
                    _run(
                      _last ?? ExportRequest(format: _format, range: _range),
                    ),
                  ),
                  child: Text(l10n.exportRetry),
                ),
              ],
            ),
            ExportStatus.idle => FilledButton(
              key: const ValueKey('export-run'),
              onPressed: () => unawaited(
                _run(ExportRequest(format: _format, range: _range)),
              ),
              child: Text(switch (_format) {
                ExportFormat.xlsx => l10n.exportRunExcel(rangeText),
                ExportFormat.csv => l10n.exportRunCsv(rangeText),
                ExportFormat.json => l10n.exportRunJson(l10n.exportRangeAll),
              }, textAlign: TextAlign.center),
            ),
          },
        ],
      ),
    );
  }
}

/// A group label of the sheet (DESIGN `picker-sheet` group header:
/// `label-md`, `on-surface-variant`).
class _GroupLabel extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      left: AppSpacing.spaceSm,
      right: AppSpacing.spaceSm,
      top: AppSpacing.spaceSm,
      bottom: AppSpacing.spaceXs,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppTypography.labelMd.copyWith(
          color: context.appColors.onSurfaceVariant,
        ),
      ),
    ),
  );
}
