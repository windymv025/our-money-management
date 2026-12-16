// Checks the layering rules of AD-1: only `lib/data/` and `lib/services/impl/`
// may import the Firebase, Sentry, AdMob, RevenueCat or SQLite SDKs, and
// `lib/domain/` stays pure Dart (no Flutter, `material_ui` or `dart:ui`).
// It also keeps the Flutter `Icons.*` set out of `lib/`: icons come from
// `material_symbols_icons` (Story 4.8, UX-DR28), and `OutlinedButton` out of
// `lib/presentation/`: a secondary action is a `TonalButton` (Story 19.2,
// UX-DR487).
//
// Usage: dart run tool/check_imports.dart [project_root]
// Exits with code 1 and lists every violation when one is found.

import 'dart:io';

/// Packages that only `lib/data/` and `lib/services/impl/` may import (the
/// SQLite reader of a Money Manager backup, Story 9.5, lives in `lib/data/`).
final RegExp forbiddenPackage = RegExp(
  r'^(firebase_\w+|cloud_firestore\w*|cloud_functions\w*|google_mobile_ads|'
  r'purchases_\w*flutter|sentry(_\w+)?|sqlite3(_\w+)?)$',
);

/// Packages that `lib/domain/` may not import: it is pure Dart.
const List<String> flutterPackages = ['flutter', 'material_ui'];

/// Folder that must stay pure Dart.
const String domainFolder = 'lib/domain/';

/// Packages that only one folder of `lib/` may import: the ad SDK stays in the
/// ads adapter (Story 17.1, AD-32).
const Map<String, String> restrictedPackages = {
  'google_mobile_ads': 'lib/services/impl/ads/',
};

/// Folders under `lib/` that may import the SDKs.
const List<String> allowedFolders = ['lib/data/', 'lib/services/impl/'];

// An import or export directive, including conditional imports, up to its `;`.
final RegExp _directive = RegExp(r'\b(?:import|export)\b[^;]*;');
final RegExp _uri = RegExp('''['"](package:[A-Za-z0-9_]+/|dart:ui['"])''');

/// Marks a use of the Flutter `Icons.*` set, in place of a package name.
const String flutterIconsUse = 'Icons.';

// `Icons.` as a whole word, so `Symbols.` and `MyIcons.` do not match.
final RegExp _flutterIcons = RegExp(r'(?<![\w.])Icons\.[A-Za-z_]');

/// Marks a use of `OutlinedButton`, in place of a package name.
const String outlinedButtonUse = 'OutlinedButton';

/// Folder where `OutlinedButton` is not used.
const String presentationFolder = 'lib/presentation/';

// `OutlinedButton` as a whole word, so `TonalButton` and
// `OutlinedButtonThemeData` do not match.
final RegExp _outlinedButton = RegExp(r'(?<![\w.])OutlinedButton(?!\w)');

/// An SDK import in a file that may not import it, or a use of `Icons.*`.
class ImportViolation {
  /// Creates a violation.
  const new(this.path, this.line, this.package);

  /// Path of the file, relative to the project root, with `/` separators.
  final String path;

  /// 1-based line of the directive.
  final int line;

  /// The forbidden package name, `dart:ui` or [flutterIconsUse].
  final String package;

  @override
  String toString() => switch (package) {
    flutterIconsUse => '$path:$line: uses Flutter Icons.*',
    outlinedButtonUse => '$path:$line: uses OutlinedButton (use TonalButton)',
    _ when package.startsWith('dart:') => '$path:$line: imports $package',
    _ => '$path:$line: imports package:$package',
  };
}

String? _forbiddenTarget(String relative, String uri) {
  final inDomain = relative.startsWith(domainFolder);
  if (uri.startsWith('dart:ui')) return inDomain ? 'dart:ui' : null;
  final package = uri.substring('package:'.length, uri.length - 1);
  if (inDomain && flutterPackages.contains(package)) return package;
  final only = restrictedPackages[package];
  if (only != null) return relative.startsWith(only) ? null : package;
  if (forbiddenPackage.hasMatch(package) &&
      !allowedFolders.any(relative.startsWith)) {
    return package;
  }
  return null;
}

/// Returns every forbidden import under `lib/` of [projectRoot].
List<ImportViolation> findViolations(Directory projectRoot) {
  final lib = Directory('${projectRoot.path}/lib');
  if (!lib.existsSync()) return const [];
  final rootPath = projectRoot.absolute.path.replaceAll(r'\', '/');
  final violations = <ImportViolation>[];
  final files =
      lib
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final absolute = file.absolute.path.replaceAll(r'\', '/');
    final relative = absolute.startsWith('$rootPath/')
        ? absolute.substring(rootPath.length + 1)
        : absolute;
    final source = file.readAsStringSync();
    for (final directive in _directive.allMatches(source)) {
      for (final uri in _uri.allMatches(directive.group(0)!)) {
        final package = _forbiddenTarget(relative, uri.group(1)!);
        if (package == null) continue;
        final line =
            '\n'
                .allMatches(source.substring(0, directive.start + uri.start))
                .length +
            1;
        violations.add(ImportViolation(relative, line, package));
      }
    }
    final lines = source.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].trimLeft().startsWith('//')) continue;
      if (_flutterIcons.hasMatch(lines[i])) {
        violations.add(ImportViolation(relative, i + 1, flutterIconsUse));
      }
      if (relative.startsWith(presentationFolder) &&
          _outlinedButton.hasMatch(lines[i])) {
        violations.add(ImportViolation(relative, i + 1, outlinedButtonUse));
      }
    }
  }
  return violations;
}

/// Runs the check on [projectRoot], writes the result to [out] and returns
/// the exit code.
int runCheck(Directory projectRoot, StringSink out) {
  final violations = findViolations(projectRoot);
  if (violations.isEmpty) {
    out.writeln('check_imports: OK');
    return 0;
  }
  out.writeln(
    'check_imports: only ${allowedFolders.join(' and ')} may import '
    'Firebase, Sentry, AdMob or RevenueCat SDKs, and $domainFolder may not '
    'import '
    'Flutter, material_ui or dart:ui (AD-1), and only '
    '${restrictedPackages.values.join(', ')} may import google_mobile_ads '
    '(AD-32), and icons come from '
    'material_symbols_icons, never Flutter Icons.* (UX-DR28), and a secondary '
    'action is a TonalButton, never an OutlinedButton (UX-DR487).',
  );
  violations.forEach(out.writeln);
  return 1;
}

void main(List<String> args) {
  final root = Directory(args.isEmpty ? '.' : args.first);
  exitCode = runCheck(root, stdout);
}
