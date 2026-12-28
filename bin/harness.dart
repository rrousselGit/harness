import 'dart:io';

import 'package:harness/harness.dart';

/// Checks the package in the directory given, by default the current one.
Future<void> main(List<String> args) async {
  final directory = args.isEmpty ? '.' : args.single;
  final results = await Future.wait([
    checkFormat(directory),
    checkAnalysis(directory),
    _checkTests(directory),
  ]);
  if (results.any((code) => code != 0)) exitCode = 1;
}

/// Each of these needs the previous one to pass.
Future<int> _checkTests(String directory) async {
  var code = await checkTests(directory);
  if (code == 0) code = checkCoverage(directory);
  if (code == 0) code = await checkMutation(directory);
  return code;
}
