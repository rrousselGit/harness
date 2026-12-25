import 'dart:io';

import 'package:harness/harness.dart';

Future<void> main() async {
  // Every check runs, even after one failed.
  final results = [await checkFormat('.'), await checkAnalysis('.')];
  if (results.any((code) => code != 0)) exitCode = 1;
}
