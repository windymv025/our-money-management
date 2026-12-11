import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_colors.dart';

/// The theme colour of the note colour [key] (`chart-1`, `chart-3`, ...,
/// `accentPalette` of DESIGN `day-note-card`), or `outline` for no colour or a
/// key this version does not know.
Color dayNoteAccentOf(AppColors colors, String? key) => switch (key) {
  'chart-1' => colors.chart1,
  'chart-3' => colors.chart3,
  'chart-5' => colors.chart5,
  'chart-6' => colors.chart6,
  'chart-7' => colors.chart7,
  'chart-8' => colors.chart8,
  _ => colors.outline,
};

/// The name of the note colour [key] in the language of [l10n], "Không màu"
/// for `null` (or a key this version does not know).
String dayNoteColorName(AppLocalizations l10n, String? key) => switch (key) {
  'chart-1' => l10n.dayNoteColorChart1,
  'chart-3' => l10n.dayNoteColorChart3,
  'chart-5' => l10n.dayNoteColorChart5,
  'chart-6' => l10n.dayNoteColorChart6,
  'chart-7' => l10n.dayNoteColorChart7,
  'chart-8' => l10n.dayNoteColorChart8,
  _ => l10n.dayNoteColorNone,
};
