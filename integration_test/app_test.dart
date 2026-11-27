import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app opens on the splash screen with ARB text', (tester) async {
    // Same flavor resolution as main(); run with --flavor dev.
    final flavor = currentFlavor();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [flavorProvider.overrideWithValue(flavor)],
        child: const OurMoneyApp(),
      ),
    );
    await tester.pumpAndSettle();
    // Keep the screen up long enough to show in the recorded video.
    await tester.pump(const Duration(seconds: 2));

    final l10n = await AppLocalizations.delegate.load(appLocale);
    expect(flavor, Flavor.dev);
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text(l10n.appTitle), findsOneWidget);
    expect(find.text(l10n.splashLoading), findsOneWidget);
  });
}
