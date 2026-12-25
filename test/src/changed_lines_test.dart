import 'dart:io';

import 'package:harness/src/changed_lines.dart';
import 'package:test/test.dart';

void main() {
  test('Finds the lines changed since the fork', () async {
    final root = Directory.systemTemp.createTempSync('harness');
    addTearDown(() => root.deleteSync(recursive: true));
    // In a subdirectory, as the packages of a monorepo are.
    final directory = '${root.path}/a';
    void write(String path, List<String> lines) => File('$directory/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(lines.map((line) => '$line\n').join());
    void git(String args) {
      final result = Process.runSync('git', [
        ...['-c', 'user.name=a', '-c', 'user.email=a@example.com'],
        ...args.split(' '),
      ], workingDirectory: root.path);
      expect(result.exitCode, 0, reason: '${result.stderr}');
    }

    write('lib/changed.dart', ['1', '2', '3', '4']);
    write('lib/shorter.dart', ['1', '2']);
    write('lib/deleted.dart', ['1']);
    git('init --quiet --initial-branch=main');
    git('add .');
    git('commit --quiet -m a');
    git('checkout --quiet -b branch');

    write('lib/changed.dart', ['1', 'two', '3', '4', '5', '6']);
    git('commit --quiet -a -m b');
    write('lib/changed.dart', ['one', 'two', '3', '4', '5', '6']);
    write('lib/shorter.dart', ['1']);
    write('lib/src/new.dart', ['1', '2']);
    write('lib/new.txt', ['1']);
    write('test/new_test.dart', ['1']);
    File('$directory/lib/deleted.dart').deleteSync();

    expect(await changedLines(directory, base: 'main'), {
      'lib/changed.dart': {1, 2, 5, 6},
      'lib/src/new.dart': {1, 2},
    });
    await expectLater(
      changedLines(directory, base: 'missing'),
      throwsA(isA<ProcessException>()),
    );
  });
}
