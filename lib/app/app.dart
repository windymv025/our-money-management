import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

/// The UI language until Story 1.7 adds the language setting.
const Locale appLocale = Locale('vi');

/// Localization delegates of the app.
///
/// Material, Cupertino and widgets localizations come from `material_ui`
/// (`GlobalMaterialLocalizations.delegates`), not from the deprecated ones in
/// `flutter_localizations` that the generated `AppLocalizations` lists.
const List<LocalizationsDelegate<Object?>> appLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

/// The root widget of OurMoney.
///
/// It keeps error reports and usage statistics in line with the user's
/// consent ([consentCollectionProvider]) for as long as the app runs.
class OurMoneyApp extends ConsumerWidget {
  /// Creates the root widget.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(consentCollectionProvider);
    return MaterialApp.router(
      routerConfig: ref.watch(routerProvider),
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      locale: appLocale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      // Follows the system until Story 1.7 adds the appearance setting.
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      // Explicit although it is the default (spec Code Map).
      // ignore: avoid_redundant_argument_values
      themeMode: ThemeMode.system,
      debugShowCheckedModeBanner: false,
    );
  }
}
