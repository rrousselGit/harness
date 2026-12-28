import 'dart:io';

import 'package:test/test.dart';

import '../../bin/harness.dart' as harness;

void main() {
  group('main', () {
    const libSource = 'int a() => 1;\n';
    const testSource = '''
import 'package:a/a.dart';
import 'package:test/test.dart';

void main() => test('a', () => expect(a(), 1));
''';
    late Directory directory;

    void write(String path, String content) => File('${directory.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);

    setUpAll(() async {
      directory = Directory.systemTemp.createTempSync('harness');
      write('pubspec.yaml', '''
name: a
environment: {sdk: ^3.12.0}
dev_dependencies: {test: any}
''');
      await Process.run('dart', [
        'pub',
        'get',
        '--offline',
      ], workingDirectory: directory.path);
      write('.gitignore', '.dart_tool/\ncoverage/\n');
      write('lib/a.dart', libSource);
      for (final args in [
        ['init', '--quiet'],
        ['add', '.'],
        [
          ...['-c', 'user.name=a', '-c', 'user.email=a@example.com'],
          ...['commit', '--quiet', '--message=a'],
        ],
        ['update-ref', 'refs/remotes/origin/main', 'HEAD'],
      ]) {
        await Process.run('git', args, workingDirectory: directory.path);
      }
    });
    tearDownAll(() => directory.deleteSync(recursive: true));
    setUp(() {
      write('lib/a.dart', libSource);
      write('test/a_test.dart', testSource);
    });
    tearDown(() => exitCode = 0);

    test('passes when every check does', () async {
      await harness.main([directory.path]);
      expect(exitCode, 0);
    });

    test('checks the current directory by default', () async {
      final script = File('bin/harness.dart').absolute.path;
      write('test/a_test.dart', '\n$testSource');
      final result = await Process.run('dart', [
        script,
      ], workingDirectory: directory.path);
      expect(result.exitCode, 1);
      expect(result.stdout, contains('Changed test/a_test.dart'));
    });

    // Each breaks a single check.
    test('fails when a file is not formatted', () async {
      write('test/a_test.dart', '\n$testSource');
      await harness.main([directory.path]);
      expect(exitCode, 1);
    });

    test('fails when the analyzer reports something', () async {
      write('test/a_test.dart', "import 'dart:io';\n$testSource");
      await harness.main([directory.path]);
      expect(exitCode, 1);
    });

    test('fails when a line is not covered', () async {
      write('lib/a.dart', '$libSource\nint b() => 2;\n');
      await harness.main([directory.path]);
      expect(exitCode, 1);
    });

    test('fails when a changed line can break unnoticed', () async {
      write('lib/a.dart', 'int a() => 2;\n');
      write('test/a_test.dart', testSource.replaceFirst('1)', 'isPositive)'));
      await harness.main([directory.path]);
      expect(exitCode, 1);
    });

    test('fails when a test does, even if the last run was covered', () async {
      await harness.main([directory.path]);
      expect(exitCode, 0);

      write('test/a_test.dart', testSource.replaceFirst('a(), 1', 'a(), 2'));
      await harness.main([directory.path]);
      expect(exitCode, 1);
    });
  });
}
