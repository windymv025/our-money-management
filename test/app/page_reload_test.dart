import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/page_reload.dart';
import 'package:our_money/app/providers.dart';

void main() {
  test('the app reloads through reloadPage, which does nothing outside the '
      'web', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(pageReloaderProvider), same(reloadPage));
    expect(reloadPage, returnsNormally);
  });

  test('updateWebApp does nothing outside the web', () {
    expect(updateWebApp, returnsNormally);
  });
}
