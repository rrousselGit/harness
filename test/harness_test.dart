import 'dart:io';

import 'package:harness/harness.dart';
import 'package:test/test.dart';

void main() {
  late Directory directory;
  late File file;
  setUp(() {
    directory = Directory.systemTemp.createTempSync('harness');
    file = File('${directory.path}/a.dart');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  test('checkFormat fails when a file is not formatted', () async {
    file.writeAsStringSync('int a = 1;\n');
    expect(await checkFormat(directory.path), 0);

    file.writeAsStringSync('int  a=1;\n');
    expect(await checkFormat(directory.path), 1);
  });

  test('checkAnalysis fails for infos too', () async {
    file.writeAsStringSync('int a = 1;\n');
    expect(await checkAnalysis(directory.path), 0);

    file.writeAsStringSync('@deprecated\nint a = 1;\n');
    File(
      '${directory.path}/analysis_options.yaml',
    ).writeAsStringSync('linter: {rules: [provide_deprecation_message]}\n');
    expect(await checkAnalysis(directory.path), isNot(0));
  });
}
