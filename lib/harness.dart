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
