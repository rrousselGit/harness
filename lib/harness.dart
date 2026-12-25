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

Future<int> _dart(List<String> args, String directory) async {
  final process = await Process.start(
    'dart',
    args,
    workingDirectory: directory,
    mode: ProcessStartMode.inheritStdio,
  );
  return process.exitCode;
}
