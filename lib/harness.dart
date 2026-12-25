import 'dart:io';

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

/// Prints the output once done, so that commands can run in parallel without
/// mixing theirs.
Future<int> _dart(List<String> args, String directory) async {
  final result = await Process.run('dart', args, workingDirectory: directory);
  stdout.write(result.stdout);
  stderr.write(result.stderr);
  return result.exitCode;
}
