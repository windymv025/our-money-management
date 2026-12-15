import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AD-10: money and rates are never a `double` in `lib/domain/`, generated
/// files included. Comments and strings may mention one; code may not.
///
/// `lib/domain/nutrition/` is the one exception: grams, kcal and kilograms
/// are not money and are `double` there (AD-35).

/// A `double` in code: the type, `toDouble(`, the `num` type, a `/` division
/// (also `/=`, but not `~/`), or a decimal literal such as `1.5` or `1e3`.
final RegExp _forbidden = RegExp(
  r'\bdouble\b|toDouble\(|\bnum\b|(?<![~/])/(?![/*])|'
  r'\b\d+\.\d+|\b\d+(\.\d+)?[eE][+-]?\d+\b',
);

/// [source] with every comment and the contents of every string literal
/// replaced by spaces, line breaks kept, so line numbers stay the same. The
/// quotes stay, and a `//` or `/*` inside a string does not start a
/// comment.
String stripComments(String source) {
  final out = StringBuffer();
  var i = 0;
  final length = source.length;

  bool startsWith(String token) => source.startsWith(token, i);

  void blank(int end) {
    for (; i < end; i++) {
      out.write(source[i] == '\n' ? '\n' : ' ');
    }
  }

  while (i < length) {
    if (startsWith('//')) {
      final end = source.indexOf('\n', i);
      blank(end == -1 ? length : end);
    } else if (startsWith('/*')) {
      // Dart block comments nest.
      var depth = 0;
      var end = i;
      while (end < length) {
        if (source.startsWith('/*', end)) {
          depth++;
          end += 2;
        } else if (source.startsWith('*/', end)) {
          depth--;
          end += 2;
          if (depth == 0) break;
        } else {
          end++;
        }
      }
      blank(end);
    } else if (source[i] == "'" || source[i] == '"') {
      final raw = i > 0 && source[i - 1] == 'r';
      final quote = source[i];
      final triple = startsWith(quote * 3);
      final close = triple ? quote * 3 : quote;
      var end = i + close.length;
      while (end < length && !source.startsWith(close, end)) {
        // An unclosed one-line string ends at the line break.
        if (!triple && source[end] == '\n') break;
        end += !raw && source[end] == r'\' ? 2 : 1;
      }
      if (end > length) end = length;
      out.write(close);
      i += close.length;
      blank(end);
      if (source.startsWith(close, i)) {
        out.write(close);
        i += close.length;
      }
    } else {
      out.write(source[i]);
      i++;
    }
  }
  return out.toString();
}

/// Marks, on the line before, a line that reads a number from stored data
/// (which may arrive as a `double`) and is not money. Give the reason after
/// the colon.
const String allowMarker = 'no-double-check:';

/// Every `file:line: text` in [source] that uses a `double`, outside
/// comments and strings, except lines right after an [allowMarker].
List<String> doubleUses(String path, String source) {
  final original = source.split('\n');
  final lines = stripComments(source).split('\n');
  return [
    for (var index = 0; index < lines.length; index++)
      if (_forbidden.hasMatch(lines[index]) &&
          !(index > 0 && original[index - 1].contains(allowMarker)))
        '$path:${index + 1}: ${lines[index].trim()}',
  ];
}

/// The folder of the Ăn uống module, where numbers are not money (AD-35).
const String nutritionFolder = 'lib/domain/nutrition/';

void main() {
  test('lib/domain/ never uses double', () {
    final files =
        Directory('lib/domain')
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .where(
              (file) =>
                  !file.path.replaceAll(r'\', '/').startsWith(nutritionFolder),
            )
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    expect(files, isNotEmpty);
    final uses = [
      for (final file in files)
        ...doubleUses(file.path.replaceAll(r'\', '/'), file.readAsStringSync()),
    ];
    expect(uses, isEmpty, reason: 'double in lib/domain/:\n${uses.join('\n')}');
  });

  group('doubleUses', () {
    test('reports the file and line of a double', () {
      const source =
          'final class Money {\n'
          '  final int minor;\n'
          '  double x = 0;\n'
          '  int get y => minor.toDouble().round();\n'
          '}\n';
      expect(doubleUses('lib/domain/a.dart', source), [
        'lib/domain/a.dart:3: double x = 0;',
        'lib/domain/a.dart:4: int get y => minor.toDouble().round();',
      ]);
    });

    test('ignores comments but not code after them', () {
      const source =
          '/// Never a `double`.\n'
          'int a = 1; // a double here is fine\n'
          '/* a double\n'
          '   /* nested double */ still a comment */ double b = 1;\n'
          'int c = 2;\n';
      expect(doubleUses('f.dart', source), ['f.dart:4: double b = 1;']);
    });

    test('a comment marker inside a string does not hide code', () {
      const source =
          "final url = 'https://example.com'; double d = 1;\n"
          'final s = "/*"; double e = 2;\n'
          "final r = r'\\'; double f = 3;\n";
      expect(doubleUses('f.dart', source), hasLength(3));
    });

    test('division, num and decimal literals count as double', () {
      const source =
          'final a = minor / 100;\n'
          'b /= 2;\n'
          'num c = 1;\n'
          'final d = 1.5;\n'
          'final e = 1e3;\n'
          'final f = minor ~/ 100;\n'
          'g ~/= 2;\n'
          'final h = 0x1e3;\n';
      expect(doubleUses('f.dart', source), [
        'f.dart:1: final a = minor / 100;',
        'f.dart:2: b /= 2;',
        'f.dart:3: num c = 1;',
        'f.dart:4: final d = 1.5;',
        'f.dart:5: final e = 1e3;',
      ]);
    });

    test('a slash, num or decimal inside a string is fine', () {
      const source =
          "final a = 'dd/MM/yyyy';\n"
          'final b = "num 1.5 double";\n'
          "final c = '''\n"
          'a / b\n'
          "''';\n"
          r"final d = r'\d+/\d+';"
          '\n';
      expect(doubleUses('f.dart', source), isEmpty);
    });

    test('a marked line is allowed, and only that line', () {
      const source =
          '// no-double-check: reads a stored number, not money.\n'
          'if (value is! num) return null;\n'
          'if (value is! num) return null;\n';
      expect(doubleUses('f.dart', source), [
        'f.dart:3: if (value is! num) return null;',
      ]);
    });

    test('words that contain double are fine', () {
      expect(
        doubleUses('f.dart', 'final doubled = 2;\nint doubleX;\n'),
        isEmpty,
      );
    });
  });
}
