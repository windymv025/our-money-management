import 'dart:io';
import 'dart:ui' show Color;

import 'package:yaml/yaml.dart';

/// Path of DESIGN.md, relative to the project root (where `flutter test`
/// runs).
const String designMdPath =
    '_bmad-output/planning-artifacts/ux-designs/'
    'ux-our-money-management-2026-11-24/DESIGN.md';

/// Reads DESIGN.md.
String readDesignMd() => File(designMdPath).readAsStringSync();

/// The YAML frontmatter of DESIGN.md (between the first two `---` lines).
YamlMap readDesignFrontmatter() {
  final lines = readDesignMd().replaceAll('\r\n', '\n').split('\n');
  if (lines.first.trim() != '---') {
    throw const FormatException('DESIGN.md has no frontmatter');
  }
  final end = lines.indexWhere((line) => line.trim() == '---', 1);
  return loadYaml(lines.sublist(1, end).join('\n')) as YamlMap;
}

/// Parses a CSS hex colour (`#RRGGBB`) into an opaque [Color].
Color parseHexColor(String hex) {
  final match = RegExp(r'^#([0-9A-Fa-f]{6})$').firstMatch(hex.trim());
  if (match == null) throw FormatException('not a #RRGGBB colour', hex);
  return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

/// Parses a CSS length in px (`34px`) into a number.
double parsePx(Object? value) {
  final text = '$value'.trim();
  if (!text.endsWith('px')) throw FormatException('not a px length', text);
  return double.parse(text.substring(0, text.length - 2));
}

/// Parses a CSS length in em (`-0.02em`) into a number.
double parseEm(Object? value) {
  final text = '$value'.trim();
  if (!text.endsWith('em')) throw FormatException('not an em length', text);
  return double.parse(text.substring(0, text.length - 2));
}

/// One layer of a CSS `box-shadow`.
typedef CssShadow = ({double x, double y, double blur, Color color});

/// Parses a CSS `box-shadow` list (`none`, or layers `x y blur rgba(...)`
/// separated by commas).
List<CssShadow> parseBoxShadow(String value) {
  final text = value.trim();
  if (text == 'none') return const [];
  final layer = RegExp(
    r'(-?[\d.]+)(?:px)?\s+(-?[\d.]+)(?:px)?\s+([\d.]+)(?:px)?\s+'
    r'rgba\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*([\d.]+)\s*\)',
  );
  final layers = layer.allMatches(text).map((m) {
    double n(int group) => double.parse(m.group(group)!);
    return (
      x: n(1),
      y: n(2),
      blur: n(3),
      color: Color.fromRGBO(n(4).toInt(), n(5).toInt(), n(6).toInt(), n(7)),
    );
  }).toList();
  final expectedLayers =
      ','.allMatches(text.replaceAll(RegExp(r'\([^)]*\)'), '')).length + 1;
  if (layers.length != expectedLayers) {
    throw FormatException('unexpected box-shadow', value);
  }
  return layers;
}

/// One row of a contrast table in DESIGN.md › Độ tương phản.
class ContrastRow {
  /// Creates a row.
  const new({
    required this.foreground,
    required this.background,
    required this.ratio,
    required this.threshold,
    required this.passes,
    required this.source,
  });

  /// Token name of the foreground, as written (with `-dark` in dark mode).
  final String foreground;

  /// Token name of the background, as written; "trắng" is already replaced
  /// by `surface-container-lowest`.
  final String background;

  /// The ratio written in the table.
  final double ratio;

  /// The highest threshold written in the table.
  final double threshold;

  /// Whether the table says "pass".
  final bool passes;

  /// The original table line.
  final String source;

  @override
  String toString() => source;
}

/// The light and dark contrast tables of DESIGN.md, in order.
({List<ContrastRow> light, List<ContrastRow> dark}) readContrastTables() {
  final lines = readDesignMd().replaceAll('\r\n', '\n').split('\n');
  final section = lines.indexWhere(
    (line) => line.startsWith('### Độ tương phản'),
  );
  List<ContrastRow> table(String heading) {
    final start = lines.indexWhere((line) => line.trim() == heading, section);
    final rows = <ContrastRow>[];
    var index = start + 1;
    while (!lines[index].startsWith('|')) {
      index++;
    }
    index += 2; // header and separator
    for (; index < lines.length && lines[index].startsWith('|'); index++) {
      rows.add(_parseContrastRow(lines[index]));
    }
    return rows;
  }

  return (light: table('**Chế độ sáng**'), dark: table('**Chế độ tối**'));
}

final RegExp _tokenName = RegExp('^[a-z][a-z0-9-]*');

ContrastRow _parseContrastRow(String line) {
  final cells = line
      .split('|')
      .map((cell) => cell.trim())
      .where((cell) => cell.isNotEmpty)
      .toList();
  final pair = cells[0].split(' / ');
  String token(String text) {
    final trimmed = text.trim();
    if (trimmed.startsWith('trắng')) return 'surface-container-lowest';
    final match = _tokenName.firstMatch(trimmed);
    if (match == null) throw FormatException('no token name', line);
    return match.group(0)!;
  }

  final thresholds = cells[3]
      .split('/')
      .map((part) => double.parse(part.trim()))
      .toList();
  return ContrastRow(
    foreground: token(pair[0]),
    background: token(pair[1]),
    ratio: double.parse(cells[2]),
    threshold: thresholds.reduce((a, b) => a > b ? a : b),
    passes: cells[4].startsWith('pass'),
    source: line,
  );
}
