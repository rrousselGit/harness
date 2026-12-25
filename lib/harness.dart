import 'dart:io';

/// Checks that the Dart files in [directory] are formatted.
///
/// Returns the exit code of `dart format`: 0 when they are.
Future<int> checkFormat(String directory) async {
  final process = await Process.start(
    'dart',
    ['format', '--output=none', '--set-exit-if-changed', '.'],
    workingDirectory: directory,
    mode: ProcessStartMode.inheritStdio,
  );
  return process.exitCode;
}
