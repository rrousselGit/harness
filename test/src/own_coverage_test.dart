import 'dart:io';

import 'package:harness/src/own_coverage.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test('Only the test of a file covers its lines', () async {
    final directory = Directory.systemTemp.createTempSync('harness');
    addTearDown(() => directory.deleteSync(recursive: true));
    void write(String path, String content) => File('${directory.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
    // The hits alternate lines and how many times they ran.
    void writeSuite(String test, {required String x, required String y}) =>
        write('coverage/suites/test/${test}_test.dart.vm.json', '''
{"type": "CodeCoverage", "coverage": [
  {"source": "package:a/src/x.dart", "hits": $x},
  {"source": "package:a/y.dart", "hits": $y},
  {"source": "${directory.uri}bin/z.dart", "hits": [1, 1]},
  {"source": "${directory.uri}test/y_test.dart", "hits": [1, 1]}
]}''');

    write('.dart_tool/package_config.json', '''
{"configVersion": 2, "packages": [
  {"name": "a", "rootUri": "../", "packageUri": "lib/"}
]}''');
    write('lib/src/x.dart', '');
    write('lib/y.dart', '');
    write('bin/z.dart', '');
    write('test/y_test.dart', '');
    writeSuite('src/x', x: '[1, 2, 3, 0]', y: '[1, 1]');
    writeSuite('y', x: '[1, 5, 3, 5]', y: '[2, 1]');
    writeSuite('bin/z', x: '[]', y: '[]');

    await writeOwnCoverage(p.relative(directory.path));

    final report = File('${directory.path}/coverage/lcov.info');
    expect(
      report.readAsStringSync().split('end_of_record\n'),
      unorderedEquals([
        allOf(contains('lib/src/x.dart\n'), contains('DA:1,2\nDA:3,0\n')),
        allOf(contains('lib/y.dart\n'), contains('DA:1,0\nDA:2,1\n')),
        allOf(contains('bin/z.dart\n'), contains('DA:1,1\n')),
        '',
      ]),
    );
    expect(uncoveredLines(p.relative(directory.path)), {
      'lib/src/x.dart': {3},
      'lib/y.dart': {1},
    });
  });
}
