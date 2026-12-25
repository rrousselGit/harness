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

  test('checkTests fails when a test does', () async {
    expect(await checkTests(directory.path), 0, reason: 'It has no tests');

    File('${directory.path}/pubspec.yaml').writeAsStringSync('''
name: a
environment: {sdk: ^3.12.0}
dev_dependencies: {test: any}
''');
    await Process.run('dart', [
      'pub',
      'get',
      '--offline',
    ], workingDirectory: directory.path);
    final test = File('${directory.path}/test/a_test.dart')
      ..createSync(recursive: true);
    File('${directory.path}/lib/a.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('int a() => 1;\n');
    String source(int expected) =>
        "import 'package:a/a.dart';\n"
        "import 'package:test/test.dart';\n"
        "void main() => test('a', () => expect(a(), $expected));\n";

    test.writeAsStringSync(source(1));
    expect(await checkTests(directory.path), 0);
    expect(
      File('${directory.path}/coverage/lcov.info').readAsStringSync(),
      allOf(contains('lib/a.dart\n'), contains('DA:1,1\n')),
    );

    test.writeAsStringSync(source(2));
    expect(await checkTests(directory.path), 1);
  });

  group('checkCoverage', () {
    void writeReport(String line) {
      final path = '${directory.resolveSymbolicLinksSync()}/lib/a.dart';
      File('${directory.path}/coverage/lcov.info')
        ..createSync(recursive: true)
        ..writeAsStringSync('SF:$path\n$line\nend_of_record\n');
    }

    test('passes without tests', () {
      expect(checkCoverage(directory.path), 0);
    });

    test('passes when every line is covered', () {
      Directory('${directory.path}/test').createSync();
      writeReport('DA:1,1');
      expect(checkCoverage(directory.path), 0);
    });

    test('fails when a line is not covered', () {
      Directory('${directory.path}/test').createSync();
      writeReport('DA:1,0');
      expect(checkCoverage(directory.path), 1);
    });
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
