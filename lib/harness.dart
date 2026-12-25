import 'dart:io';

import 'src/changed_lines.dart';
import 'src/own_coverage.dart';

/// Checks that the Dart files in [directory] are formatted.
///
/// Returns the exit code of `dart format`: 0 when they are.
Future<int> checkFormat(String directory) =>
    _dart(['format', '--output=none', '--set-exit-if-changed', '.'], directory);

/// Checks that the analyzer reports nothing in [directory], infos included.
///
/// Returns the exit code of `dart analyze`: 0 when it does not.
Future<int> checkAnalysis(String directory) =>
    _dart(['analyze', '--fatal-infos'], directory);

/// Checks that the tests of [directory] pass, if it has any, and writes which
/// lines they run to its `coverage/lcov.info` (see [writeOwnCoverage]).
///
/// Returns the exit code of `dart test`: 0 when they do.
Future<int> checkTests(String directory) async {
  if (!Directory('$directory/test').existsSync()) return 0;
  // So that test files removed since the last run do not count.
  final suites = Directory('$directory/coverage/suites');
  if (suites.existsSync()) suites.deleteSync(recursive: true);

  final code = await _dart(['test', '--coverage=coverage/suites'], directory);
  if (code == 0) await writeOwnCoverage(directory);
  return code;
}

/// Checks that the tests cover the lines of `lib/` that changed since the
/// branch forked from [base], with the report that [checkTests] left.
///
/// Returns 0 when they do, or when [directory] has no tests.
Future<int> checkCoverage(
  String directory, {
  String base = 'origin/main',
}) async {
  if (!Directory('$directory/test').existsSync()) return 0;
  final uncovered = uncoveredLines(directory);
  final changed = await changedLines(directory, base: base);
  final problems = [
    for (final MapEntry(key: path, value: lines) in changed.entries)
      for (final line in lines.intersection(uncovered[path] ?? const {}))
        '$path:$line\n',
  ];
  stdout.writeln(
    '${problems.isEmpty ? 'ok  ' : 'FAIL'} coverage of the lines changed since '
    '$base',
  );
  if (problems.isEmpty) return 0;
  stdout.writeln('Not run by the test of their file:\n${problems.join()}');
  return 1;
}

/// Prints one line when the command passes, and its output only when it fails.
///
/// Both are printed at once when the command ends, so that the logs of commands
/// running in parallel do not mix.
Future<int> _dart(List<String> args, String directory) async {
  final result = await Process.run('dart', args, workingDirectory: directory);
  final passed = result.exitCode == 0;
  stdout.writeln('${passed ? 'ok  ' : 'FAIL'} dart ${args.join(' ')}');
  if (!passed) stdout.writeln('${result.stdout}${result.stderr}');
  return result.exitCode;
}
