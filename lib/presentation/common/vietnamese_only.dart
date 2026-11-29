import 'package:material_ui/material_ui.dart';

/// Shows [child] in Vietnamese whatever the app language, for a part that
/// has no English text yet.
///
/// The strings below come from the Vietnamese ARB file, and screen readers
/// read them with a Vietnamese voice (`Localizations.override` sets the
/// semantics locale of the subtree). Every key must still exist in
/// `app_en.arb`; this is a deliberate choice, never a silent fallback.
class VietnameseOnly extends StatelessWidget {
  /// Shows [child] in Vietnamese.
  const new({super.key, required this.child});

  /// The part shown in Vietnamese.
  final Widget child;

  /// The locale of the subtree.
  static const Locale locale = Locale('vi');

  @override
  Widget build(BuildContext context) =>
      Localizations.override(context: context, locale: locale, child: child);
}
