import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The only file under `lib/` that may hold colour values.
const String tokenFile = 'lib/presentation/theme/design_tokens.dart';

/// Colour literals that may only appear in [tokenFile]: hex `0xAARRGGBB`,
/// `Color(0x…)`, CSS `#RRGGBB` / `#AARRGGBB`, the `Color.fromARGB`,
/// `Color.fromRGBO` and `Color.from` constructors, decimal `Color(…)`, named
/// `Colors.*` except `Colors.transparent`, `CupertinoColors.*`, and colours
/// computed by code (`ColorScheme.fromSeed`/`fromSwatch`/`fromImageProvider`,
/// `HSLColor`/`HSVColor`).
final List<RegExp> colorLiteralPatterns = [
  RegExp(r'\b0x[0-9A-Fa-f]{8}\b'),
  RegExp(r'\bColor\(\s*0x'),
  RegExp(r'(?<![\w&])#(?:[0-9A-Fa-f]{8}|[0-9A-Fa-f]{6})\b'),
  RegExp(r'\bColor\.(?:fromARGB|fromRGBO|from)\s*\('),
  RegExp(r'\bColors\.(?!transparent\b)\w+'),
  RegExp(r'\bCupertinoColors\.\w+'),
  RegExp(r'\bColor\(\s*\d'),
  RegExp(r'\bColorScheme\.(?:fromSeed|fromSwatch|fromImageProvider)\b'),
  RegExp(r'\b(?:HSLColor|HSVColor)\.from\w+'),
];

/// The colour literals found in [source], one entry per match.
List<String> findColorLiterals(String source) => [
  for (final pattern in colorLiteralPatterns)
    for (final match in pattern.allMatches(source)) match.group(0)!,
];

bool _isGenerated(String path) =>
    path.endsWith('.g.dart') ||
    path.endsWith('.freezed.dart') ||
    path.endsWith('.mocks.dart') ||
    path.startsWith('lib/l10n/gen/');

void main() {
  group('findColorLiterals', () {
    test('catches every kind of colour literal', () {
      expect(findColorLiterals('const c = Color(0xFF0F766E);'), isNotEmpty);
      expect(findColorLiterals("final hex = '#0F766E';"), ['#0F766E']);
      expect(findColorLiterals('color: Colors.red,'), ['Colors.red']);
      expect(findColorLiterals('Color.fromARGB(255, 1, 2, 3)'), isNotEmpty);
      expect(findColorLiterals('Color.fromRGBO(1, 2, 3, 0.5)'), isNotEmpty);
      expect(findColorLiterals('Color.from(alpha: 1, red: 0)'), isNotEmpty);
      expect(findColorLiterals('final argb = 0x80FFFFFF;'), ['0x80FFFFFF']);
      expect(findColorLiterals('color: CupertinoColors.systemRed,'), [
        'CupertinoColors.systemRed',
      ]);
      expect(findColorLiterals('const c = Color(4278190080);'), isNotEmpty);
      expect(findColorLiterals('ColorScheme.fromSeed(seedColor: seed)'), [
        'ColorScheme.fromSeed',
      ]);
      expect(findColorLiterals('ColorScheme.fromSwatch()'), isNotEmpty);
      expect(findColorLiterals('HSLColor.fromAHSL(1, 170, 0.8, 0.3)'), [
        'HSLColor.fromAHSL',
      ]);
      expect(findColorLiterals('HSVColor.fromColor(c).toColor()'), isNotEmpty);
    });

    test('allows transparent, token names and small hex numbers', () {
      expect(findColorLiterals('surfaceTint: Colors.transparent,'), isEmpty);
      expect(findColorLiterals('context.appColors.primary'), isEmpty);
      expect(findColorLiterals('AppColors.light.surface'), isEmpty);
      expect(findColorLiterals('bytes[6] = 0x70 | (counter >> 8);'), isEmpty);
      expect(findColorLiterals('const max = 0xfff;'), isEmpty);
      expect(findColorLiterals('final html = "&#039;";'), isEmpty);
    });
  });

  test('no colour literal under lib/ outside the token file', () {
    final files =
        Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .map((file) => file.path.replaceAll(r'\', '/'))
            .where((path) => path.endsWith('.dart'))
            .where((path) => !_isGenerated(path) && path != tokenFile)
            .toList()
          ..sort();
    expect(files, isNotEmpty);

    final findings = <String>[
      for (final path in files)
        for (final literal in findColorLiterals(File(path).readAsStringSync()))
          '$path: $literal',
    ];

    expect(findings, isEmpty);
  });

  test('the token file exists and holds the colours', () {
    expect(findColorLiterals(File(tokenFile).readAsStringSync()), isNotEmpty);
  });
}
