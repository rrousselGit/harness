import 'dart:io';

import 'package:test/test.dart';

import '../../bin/harness.dart' as harness;

void main() {
  test('Fails when a check does', () async {
    final previous = Directory.current;
    final directory = Directory.systemTemp.createTempSync('harness');
    addTearDown(() {
      exitCode = 0;
      Directory.current = previous;
      directory.deleteSync(recursive: true);
    });
    Directory.current = directory;
    final file = File('a.dart')..writeAsStringSync('int a = 1;\n');
    await harness.main();
    expect(exitCode, 0);

    file.writeAsStringSync('int  a=1;\n');
    await harness.main();
    expect(exitCode, 1);
  });
}
