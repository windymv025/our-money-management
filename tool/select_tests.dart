// Picks the `flutter test` files related to a set of changed files, for the
// quick checks after each story of a batch epic run
// (`tool/automation/local_ci.sh quick`). The epic's full run of every test
// catches what this misses (a test that reaches a changed file only through
// other files).
//
// Usage: <changed paths, one per line> |
//   dart run tool/select_tests.dart [--arb-additions-only] [project_root]
// Prints `full: <reason>` when the whole suite must run, otherwise the
// selected test files, one per line (none when nothing is related).
// --arb-additions-only says the ARB files only gained keys (local_ci.sh
// checks the diff): new strings cannot break an existing test, so the ARB
// files then select the `test/l10n/` tests instead of the whole suite.
//
// A test file is selected when:
// - it changed itself;
// - it mirrors a changed `lib/<path>.dart` (`test/<path>_test.dart`), or sits
//   under the mirrored folder `test/<folder of path>/`;
// - it imports a changed Dart file under `lib/`, `tool/` or `test/` (a
//   package or a relative import), or `tool/<path>.dart` changed and it is
//   `test/tool/<path>_test.dart`;
// - a changed golden image belongs to its folder (by name, else the folder);
// - it, or a test helper it imports, names a changed file that is not Dart
//   (an asset, a fixture, a document a test reads).
// Shared files ([fullReasonFor]) need the whole suite.

import 'dart:io';

/// Files whose change can affect any test.
const List<String> broadFiles = [
  'pubspec.yaml',
  'pubspec.lock',
  'analysis_options.yaml',
  'build.yaml',
  'dart_test.yaml',
  'l10n.yaml',
];

/// Folders whose change can affect any test: the app frame, the strings, the
/// test helpers, the theme and shared widgets every screen uses, money and
/// the core types (Result, Failure, IDs) of the domain, and the fonts the
/// goldens render with.
const List<String> broadFolders = [
  'lib/app/',
  'lib/l10n/',
  'lib/presentation/theme/',
  'lib/presentation/common/',
  'lib/presentation/shell/',
  'lib/domain/core/',
  'lib/domain/money/',
  'test/support/',
  'assets/fonts/',
];

/// Returns why [path] needs the whole suite, or null when it does not.
String? fullReasonFor(String path) {
  if (broadFiles.contains(path)) return '$path changed';
  if (path.split('/').last == 'flutter_test_config.dart') {
    return '$path changed';
  }
  for (final folder in broadFolders) {
    if (path.startsWith(folder)) return '$path changed (shared: $folder)';
  }
  // lib/main.dart and other files at the top of lib/.
  if (path.startsWith('lib/') && !path.substring(4).contains('/')) {
    return '$path changed';
  }
  return null;
}

/// The result of [selectTests]: the reason to run everything, or the files.
final class Selection {
  const new full(String this.fullReason) : files = const [];
  const new files(this.files) : fullReason = null;

  /// Why the whole suite must run, or null.
  final String? fullReason;

  /// The selected test files, sorted.
  final List<String> files;
}

final RegExp _directive = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// The project paths that the Dart file [file] imports, exports or includes
/// as a part ([source] is its text): `package:<packageName>/x` becomes
/// `lib/x`, relative URIs are resolved; other packages and `dart:` are left
/// out.
Set<String> importsOf(String file, String source, String packageName) {
  final result = <String>{};
  final folder = file.contains('/')
      ? file.substring(0, file.lastIndexOf('/'))
      : '';
  for (final match in _directive.allMatches(source)) {
    final uri = match.group(1)!;
    if (uri.startsWith('package:$packageName/')) {
      result.add('lib/${uri.substring('package:$packageName/'.length)}');
    } else if (!uri.contains(':')) {
      final joined = normalize(folder.isEmpty ? uri : '$folder/$uri');
      if (joined != null) result.add(joined);
    }
  }
  return result;
}

/// Resolves `.` and `..` in a `/`-separated relative path; null when it
/// leaves the project.
String? normalize(String path) {
  final parts = <String>[];
  for (final part in path.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (parts.isEmpty) return null;
      parts.removeLast();
    } else {
      parts.add(part);
    }
  }
  return parts.join('/');
}

bool _isTest(String path) =>
    path.startsWith('test/') &&
    path.endsWith('_test.dart') &&
    !path.startsWith('test/rules/');

/// Selects the tests for [changed] (project-relative, `/`-separated paths).
///
/// [sources] holds the text of every Dart file under `test/` (tests and
/// helpers), by path; [packageName] is the `name` of `pubspec.yaml`.
///
/// With [arbAdditionsOnly], changed ARB files under `lib/l10n/` select the
/// `test/l10n/` tests instead of the whole suite.
Selection selectTests(
  Iterable<String> changed,
  Map<String, String> sources, {
  required String packageName,
  bool arbAdditionsOnly = false,
}) {
  final changedFiles = changed
      .map((path) => path.trim().replaceAll(r'\', '/'))
      .where((path) => path.isNotEmpty)
      .toSet();
  bool isArb(String path) =>
      path.startsWith('lib/l10n/') && path.endsWith('.arb');
  for (final path in changedFiles) {
    if (arbAdditionsOnly && isArb(path)) continue;
    final reason = fullReasonFor(path);
    if (reason != null) return Selection.full(reason);
  }

  final tests = sources.keys.where(_isTest).toSet();
  final imports = {
    for (final entry in sources.entries)
      entry.key: importsOf(entry.key, entry.value, packageName),
  };
  Iterable<String> testsImporting(String path) =>
      tests.where((test) => imports[test]!.contains(path));

  final selected = <String>{};
  for (final path in changedFiles) {
    if (path.startsWith('test/rules/')) continue;
    if (isArb(path)) {
      selected.addAll(tests.where((test) => test.startsWith('test/l10n/')));
      continue;
    }
    if (_isTest(path)) {
      if (tests.contains(path)) selected.add(path);
      continue;
    }
    if (path.endsWith('.dart')) {
      if (path.startsWith('lib/')) {
        final mirror = 'test/${path.substring(4, path.length - 5)}_test.dart';
        if (tests.contains(mirror)) selected.add(mirror);
        final folder = 'test/${path.substring(4, path.lastIndexOf('/'))}/';
        selected.addAll(tests.where((test) => test.startsWith(folder)));
      } else if (path.startsWith('tool/')) {
        final mirror = 'test/${path.substring(0, path.length - 5)}_test.dart';
        if (tests.contains(mirror)) selected.add(mirror);
      }
      selected.addAll(testsImporting(path));
      continue;
    }
    final goldens = path.indexOf('/goldens/');
    if (path.startsWith('test/') && goldens > 0) {
      final folder = path.substring(0, goldens + 1);
      final inFolder = tests.where(
        (test) =>
            test.startsWith(folder) &&
            !test.substring(folder.length).contains('/'),
      );
      final name = path.split('/').last.replaceAll(RegExp(r'\.png$'), '');
      final naming = inFolder.where((test) => sources[test]!.contains(name));
      selected.addAll(naming.isNotEmpty ? naming : inFolder);
      continue;
    }
    // Any other file: the tests, or the importers of the helpers, that name
    // it by its path or its file name.
    final name = path.split('/').last;
    for (final entry in sources.entries) {
      if (!entry.value.contains(path) && !entry.value.contains(name)) continue;
      if (_isTest(entry.key)) {
        selected.add(entry.key);
      } else {
        selected.addAll(testsImporting(entry.key));
      }
    }
  }
  return Selection.files(selected.toList()..sort());
}

/// The `name` field of the `pubspec.yaml` text [pubspec].
String packageNameOf(String pubspec) =>
    RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(pubspec)!.group(1)!;

void main(List<String> args) {
  final arbAdditionsOnly = args.contains('--arb-additions-only');
  final rest = args.where((arg) => arg != '--arb-additions-only').toList();
  final root = rest.isEmpty ? Directory.current.path : rest.first;
  String relative(String path) =>
      path.substring(root.length + 1).replaceAll(r'\', '/');
  final packageName = packageNameOf(
    File('$root/pubspec.yaml').readAsStringSync(),
  );
  final sources = <String, String>{};
  final testDir = Directory('$root/test');
  if (testDir.existsSync()) {
    for (final entity in testDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = relative(entity.path);
      if (path.contains('/node_modules/')) continue;
      sources[path] = entity.readAsStringSync();
    }
  }
  final changed = <String>[];
  String? line;
  while ((line = stdin.readLineSync()) != null) {
    changed.add(line!);
  }
  final selection = selectTests(
    changed,
    sources,
    packageName: packageName,
    arbAdditionsOnly: arbAdditionsOnly,
  );
  if (selection.fullReason != null) {
    stdout.writeln('full: ${selection.fullReason}');
  } else {
    selection.files.forEach(stdout.writeln);
  }
}
