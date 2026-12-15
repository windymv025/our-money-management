import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ads/ad_request_options.dart';
import 'package:our_money/services/impl/ads/ad_request_mapper.dart';

void main() {
  test('the SDK request is non-personalized (npa=1) and untargeted', () {
    final request = toAdRequest(buildAdRequestOptions());

    expect(request.extras, {'npa': '1'});
    expect(request.nonPersonalizedAds, isTrue);
    expect(request.keywords, isNull);
    expect(request.contentUrl, isNull);
    expect(request.neighboringContentUrls, isNull);
    expect(request.mediationExtras, isNull);
  });

  test('the SDK configuration caps the content rating at PG', () {
    final configuration = toRequestConfiguration(buildAdRequestOptions());

    expect(configuration.maxAdContentRating, 'PG');
    expect(configuration.testDeviceIds, isNull);
  });
}
