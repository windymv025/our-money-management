import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';

void main() {
  Uri? originFor(Flavor flavor, {required bool isWeb}) {
    final container = ProviderContainer(
      overrides: [
        flavorProvider.overrideWithValue(flavor),
        isWebProvider.overrideWithValue(isWeb),
      ],
    );
    addTearDown(container.dispose);
    return container.read(inviteLinkOriginProvider);
  }

  test('Android: the web app of the flavor, none for prod yet', () {
    expect(originFor(Flavor.dev, isWeb: false), Uri.parse(devWebOrigin));
    expect(originFor(Flavor.prod, isWeb: false), isNull);
  });

  test('web: the page origin, none when the page is not http(s)', () {
    // Tests run from a file: URI, which has no web origin.
    expect(Uri.base.isScheme('file'), isTrue);
    expect(originFor(Flavor.prod, isWeb: true), isNull);
  });
}
