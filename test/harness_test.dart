import 'dart:io';

import 'package:harness/harness.dart';
import 'package:test/test.dart';

void main() {
  test('checkFormat fails when a file is not formatted', () async {
    final directory = Directory.systemTemp.createTempSync('harness');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/a.dart');

    file.writeAsStringSync('int a = 1;\n');
    expect(await checkFormat(directory.path), 0);

    file.writeAsStringSync('int  a=1;\n');
    expect(await checkFormat(directory.path), 1);
  });
}
