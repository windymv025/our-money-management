import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_colors.dart';

/// The theme colour of the note colour [key] (`accentPalette` of DESIGN
/// `day-note-card`), or `outline` for no colour or a key this version does
/// not know. The stored keys `chart-1`, `chart-3`, ... are only names: notes
/// kept their colours when the chart colours changed (Story 24.17).
Color dayNoteAccentOf(AppColors colors, String? key) => switch (key) {
  'chart-1' => colors.noteViolet,
  'chart-3' => colors.noteBlue,
  'chart-5' => colors.noteCyan,
  'chart-6' => colors.noteIndigo,
  'chart-7' => colors.noteMagenta,
  'chart-8' => colors.notePink,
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
