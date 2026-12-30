import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show appLocalizationsDelegates;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/impl/ads/adsense_config.dart';
import 'package:our_money/services/impl/ads/sample_ads_service.dart';

void main() {
  test('AdSenseConfig is valid only with IDs of the right form', () {
    bool valid(String client, String slot) =>
        AdSenseConfig(client: client, bannerSlot: slot).isValid;

    expect(valid('ca-pub-1234567890123456', '1234567890'), isTrue);
    expect(valid('', ''), isFalse);
    expect(valid('ca-pub-1234567890123456', ''), isFalse);
    expect(valid('pub-1234567890123456', '1234567890'), isFalse);
    expect(valid('ca-pub-1234567890123456&x=1', '1234567890'), isFalse);
    expect(AdSenseConfig.fromEnvironment.isValid, isFalse);
  });

  test('adSenseBannerSize fits the width and the 64 px of the strip', () {
    expect(adSenseBannerSize(319), isNull);
    expect(adSenseBannerSize(double.infinity), isNull);
    expect(adSenseBannerSize(360), (width: 320, height: 50));
    expect(adSenseBannerSize(1200), (width: 468, height: 60));
  });

  group('SampleAdsService', () {
    test('answers blocked before initialize and after dispose', () async {
      final service = SampleAdsService();
      Future<AdLoadResult> load() =>
          service.loadBanner(AdPlacement.bannerReports, 390);

      expect(await load(), isA<AdLoadFailed>());
      await service.initialize(AdRequestPolicy());
      expect(await load(), isA<AdLoaded>());
      await service.dispose();
      expect(await load(), isA<AdLoadFailed>());
    });

    testWidgets('draws a banner of the ad size', (tester) async {
      final service = SampleAdsService();
      await service.initialize(AdRequestPolicy());
      final result = await service.loadBanner(AdPlacement.bannerReports, 390);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Center(child: service.buildView((result as AdLoaded).handle)),
        ),
      );

      final text = find.text('Quảng cáo mẫu');
      expect(text, findsOneWidget);
      expect(
        tester.getSize(
          find.ancestor(of: text, matching: find.byType(ColoredBox)).first,
        ),
        const Size(320, 50),
      );
    });
  });
}
