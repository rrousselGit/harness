import 'dart:io';

import 'package:harness/harness.dart';

Future<void> main() async {
  final results = await Future.wait([
    checkFormat('.'),
    checkAnalysis('.'),
    checkTests('.'),
  ]);
  if (results.any((code) => code != 0)) exitCode = 1;
}
