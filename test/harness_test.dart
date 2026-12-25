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

  test('Only the checks that fail show their output', () async {
    file.writeAsStringSync('int  a=1;\n');
    final result = await Process.run('dart', [
      File('bin/harness.dart').absolute.path,
    ], workingDirectory: directory.path);

    expect(result.exitCode, 1);
    expect(
      result.stdout,
      allOf(
        contains(
          'FAIL dart format --output=none --set-exit-if-changed .\n'
          'Changed a.dart\n',
        ),
        contains('ok   dart analyze --fatal-infos\n'),
        isNot(contains('No issues found')),
      ),
    );
  });
}
