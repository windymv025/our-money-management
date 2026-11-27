import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';

import 'support/screenshots.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app opens on the splash screen with ARB text', (tester) async {
    // Same flavor resolution as main(): `--flavor dev` on Android,
    // `--dart-define=FLAVOR=dev` on web.
    final flavor = currentFlavor();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [flavorProvider.overrideWithValue(flavor)],
        child: const OurMoneyApp(),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(appLocale);
    expect(flavor, Flavor.dev);
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text(l10n.appTitle), findsOneWidget);
    expect(find.text(l10n.splashLoading), findsOneWidget);

    await takeScreenshot(binding, tester, '01-splash');
  });
}
