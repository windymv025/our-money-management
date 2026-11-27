import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/flavor.dart';

void main() {
  group('resolveFlavor', () {
    test('reads the Android --flavor value', () {
      expect(resolveFlavor(buildFlavor: 'dev', dartDefine: null), Flavor.dev);
      expect(resolveFlavor(buildFlavor: 'prod', dartDefine: ''), Flavor.prod);
    });

    test('reads the web FLAVOR dart-define', () {
      expect(resolveFlavor(buildFlavor: null, dartDefine: 'prod'), Flavor.prod);
      expect(resolveFlavor(buildFlavor: null, dartDefine: 'dev'), Flavor.dev);
    });

    test('accepts both when they agree', () {
      expect(
        resolveFlavor(buildFlavor: 'prod', dartDefine: 'prod'),
        Flavor.prod,
      );
    });

    test('throws StateError when the flavor is missing', () {
      expect(
        () => resolveFlavor(buildFlavor: null, dartDefine: null),
        throwsStateError,
      );
      expect(
        () => resolveFlavor(buildFlavor: '', dartDefine: ' '),
        throwsStateError,
      );
    });

    test('throws StateError when the flavor is unknown', () {
      expect(
        () => resolveFlavor(buildFlavor: null, dartDefine: 'staging'),
        throwsStateError,
      );
      expect(
        () => resolveFlavor(buildFlavor: 'Prod', dartDefine: null),
        throwsStateError,
      );
    });

    test('throws StateError when --flavor and FLAVOR disagree', () {
      expect(
        () => resolveFlavor(buildFlavor: 'dev', dartDefine: 'prod'),
        throwsStateError,
      );
    });
  });
}
