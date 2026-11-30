import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/services/home_screen_hint_service.dart';
import 'package:our_money/services/impl/home_screen_hint/browser_home_screen_hint_service.dart';
import 'package:our_money/services/impl/home_screen_hint/home_screen_hint_service.dart';

import '../support/fake_home_screen_hint_service.dart';

const String _iphoneSafari =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 '
    'Safari/604.1';

const Map<String, String> _notIphoneSafari = {
  'Chrome on iOS':
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) CriOS/126.0.6478.54 '
      'Mobile/15E148 Safari/604.1',
  'Firefox on iOS':
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) FxiOS/127.0 Mobile/15E148 '
      'Safari/605.1.15',
  'Edge on iOS':
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 '
      'EdgiOS/126.2592.56 Mobile/15E148 Safari/605.1.15',
  'Opera on iOS':
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 '
      'Safari/604.1 OPT/4.8.0',
  'Opera Mini on iOS':
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 '
      'OPiOS/16.0.14.122053 Mobile/15E148 Safari/9537.53',
  'the Google app on iOS':
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 '
      'GSA/322.0.648915268 Mobile/15E148 Safari/604.1',
  'DuckDuckGo on iOS':
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 '
      'DuckDuckGo/7 Safari/605.1.15',
  'Yandex on iOS':
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 '
      'YaBrowser/24.6.4.580.10 SA/3 Mobile/15E148 Safari/604.1',
  'Zalo in-app browser':
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 '
      'Zalo iOS/24.07.01',
  'Facebook in-app browser':
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/21F79 '
      '[FBAN/FBIOS;FBAV/470.0.0.43.109;FBBV/615146163;FBDV/iPhone15,2;'
      'FBMD/iPhone;FBSN/iOS;FBSV/17.5;FBSS/3;FBID/phone;FBLC/vi_VN;FBOP/5]',
  'Safari on iPad':
      'Mozilla/5.0 (iPad; CPU OS 17_5 like Mac OS X) AppleWebKit/605.1.15 '
      '(KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1',
  'Safari on Mac (and iPad as a desktop)':
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 '
      '(KHTML, like Gecko) Version/17.5 Safari/605.1.15',
  'Chrome on Android':
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
  'Chrome on Windows':
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
  'an empty user agent': '',
};

/// A browser service over a [store] map, optionally failing to read or
/// write.
BrowserHomeScreenHintService _browser({
  String userAgent = _iphoneSafari,
  bool standalone = false,
  Map<String, String>? store,
  bool readFails = false,
  bool writeFails = false,
}) {
  final values = store ?? {};
  return BrowserHomeScreenHintService(
    userAgent: userAgent,
    standalone: standalone,
    readStored: (key) {
      if (readFails) throw StateError('SecurityError');
      return values[key];
    },
    writeStored: (key, value) {
      if (writeFails) throw StateError('QuotaExceededError');
      values[key] = value;
    },
  );
}

void main() {
  group('isIphoneSafari', () {
    test('Safari on an iPhone', () {
      expect(isIphoneSafari(_iphoneSafari), isTrue);
    });

    test('Safari on an iPod touch', () {
      expect(
        isIphoneSafari(
          'Mozilla/5.0 (iPod touch; CPU iPhone OS 15_7 like Mac OS X) '
          'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.6 '
          'Mobile/15E148 Safari/604.1',
        ),
        isTrue,
      );
    });

    for (final MapEntry(key: name, value: userAgent)
        in _notIphoneSafari.entries) {
      test('not $name', () {
        expect(isIphoneSafari(userAgent), isFalse);
      });
    }
  });

  group('shouldShowHomeScreenHint', () {
    test('in a Safari tab on an iPhone, not shown yet: shows', () {
      expect(shouldShowHomeScreenHint(FakeHomeScreenHintService()), isTrue);
    });

    test('shown before: does not show', () {
      expect(
        shouldShowHomeScreenHint(FakeHomeScreenHintService(wasShown: true)),
        isFalse,
      );
    });

    test('not a Safari tab on an iPhone: does not show', () {
      expect(
        shouldShowHomeScreenHint(
          FakeHomeScreenHintService(inIphoneSafariTab: false),
        ),
        isFalse,
      );
    });

    test('outside the web: never shows', () {
      const service = NoHomeScreenHintService();
      expect(service.markShown, returnsNormally);
      expect(service.inIphoneSafariTab, isFalse);
      expect(shouldShowHomeScreenHint(service), isFalse);
    });
  });

  group('BrowserHomeScreenHintService', () {
    test('a Safari tab on an iPhone', () {
      expect(_browser().inIphoneSafariTab, isTrue);
      expect(_browser().onIphoneSafari, isTrue);
    });

    test('opened from the Home Screen is not a tab, but still Safari on an '
        'iPhone', () {
      expect(_browser(standalone: true).inIphoneSafariTab, isFalse);
      expect(_browser(standalone: true).onIphoneSafari, isTrue);
    });

    test('another browser is not Safari', () {
      final other = _browser(userAgent: _notIphoneSafari['Chrome on iOS']!);
      expect(other.inIphoneSafariTab, isFalse);
      expect(other.onIphoneSafari, isFalse);
    });

    test('markShown stores the key, and a later page load reads it', () {
      final store = <String, String>{};
      final first = _browser(store: store);
      expect(first.wasShown, isFalse);

      first.markShown();

      expect(first.wasShown, isTrue);
      expect(store.keys, [homeScreenHintShownKey]);
      expect(homeScreenHintShownKey, 'ourmoney.home_screen_hint_shown');
      expect(_browser(store: store).wasShown, isTrue);
      expect(shouldShowHomeScreenHint(_browser(store: store)), isFalse);
    });

    test('storage that cannot be written: remembered for this page load', () {
      final service = _browser(writeFails: true);

      expect(service.markShown, returnsNormally);

      expect(service.wasShown, isTrue);
      expect(shouldShowHomeScreenHint(service), isFalse);
    });

    test('storage that cannot be read: not shown yet, then remembered', () {
      final service = _browser(readFails: true);
      expect(service.wasShown, isFalse);

      service.markShown();

      expect(service.wasShown, isTrue);
    });
  });

  test('outside the web the app gets NoHomeScreenHintService', () {
    expect(createHomeScreenHintService(), isA<NoHomeScreenHintService>());
    expect(const NoHomeScreenHintService().onIphoneSafari, isFalse);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      container.read(homeScreenHintServiceProvider),
      isA<NoHomeScreenHintService>(),
    );
  });
}
