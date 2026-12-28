import 'dart:io';

import 'package:harness/harness.dart';

/// Checks the package in the directory given, by default the current one.
Future<void> main(List<String> args) async {
  final directory = args.isEmpty ? '.' : args.single;
  final results = await Future.wait([
    checkFormat(directory),
    checkAnalysis(directory),
    checkTests(
      directory,
    ).then((code) => code == 0 ? checkCoverage(directory) : code),
  ]);
  if (results.any((code) => code != 0)) exitCode = 1;
}
