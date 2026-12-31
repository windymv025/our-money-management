import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/web_semantics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.windows);

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    releaseSemanticsForTest();
  });

  for (final phone in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('in the browser of a phone (${phone.name}) it stays off', () {
      debugDefaultTargetPlatformOverride = phone;

      keepSemanticsOn(isWeb: true);

      expect(SemanticsBinding.instance.semanticsEnabled, isFalse);
    });
  }

  test('on a computer the semantics tree is on from the start, without the '
      '"Enable accessibility" button', () {
    expect(SemanticsBinding.instance.semanticsEnabled, isFalse);

    keepSemanticsOn(isWeb: true);

    expect(SemanticsBinding.instance.semanticsEnabled, isTrue);
  });

  test('calling it again takes no second handle', () {
    keepSemanticsOn(isWeb: true);
    keepSemanticsOn(isWeb: true);
    releaseSemanticsForTest();

    expect(SemanticsBinding.instance.semanticsEnabled, isFalse);
  });

  test('outside the web it leaves semantics to the platform', () {
    keepSemanticsOn(isWeb: false);

    expect(SemanticsBinding.instance.semanticsEnabled, isFalse);
  });
}
