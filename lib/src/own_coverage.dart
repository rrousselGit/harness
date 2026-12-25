import 'dart:io';

import 'package:coverage/coverage.dart';
import 'package:path/path.dart' as p;

/// Merges what `dart test --coverage=coverage/suites` wrote for each test file
/// of [directory] into `coverage/lcov.info`.
///
/// Only `test/**/x_test.dart` covers the lines of `lib/**/x.dart`. Those that
/// only other tests run are listed as not covered, as nothing checks them.
Future<void> writeOwnCoverage(String directory) async {
  const suffix = '_test.dart.vm.json';
  final merged = <String, HitMap>{};
  final suites = Directory('$directory/coverage/suites/test');
  for (final file in suites.listSync(recursive: true).whereType<File>()) {
    final path = p.url.joinAll(
      p.split(p.relative(file.path, from: suites.path)),
    );
    if (!path.endsWith(suffix)) continue;
    final tested = '${path.substring(0, path.length - suffix.length)}.dart';

    final hits = await HitMap.parseFiles([file]);
    for (final MapEntry(key: source, value: HitMap(:lineHits))
        in hits.entries) {
      // Without the name of the package: package:a/src/x.dart -> src/x.dart
      if (source.substring(source.indexOf('/') + 1) == tested) continue;
      lineHits.updateAll((line, hits) => 0);
    }
    merged.merge(hits);
  }
  final resolver = await Resolver.create(packagePath: directory);
  File('$directory/coverage/lcov.info').writeAsStringSync(
    // The resolver follows symbolic links, and `reportOn` does not.
    merged.formatLcov(resolver, reportOn: [p.join(_real(directory), 'lib')]),
  );
}

/// The lines that `coverage/lcov.info` of [directory] lists as not covered, by
/// path relative to [directory].
Map<String, Set<int>> uncoveredLines(String directory) {
  final result = <String, Set<int>>{};
  var path = '';
  final report = File('$directory/coverage/lcov.info');
  for (final line in report.readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      final relative = p.relative(line.substring(3), from: _real(directory));
      path = p.url.joinAll(p.split(relative));
    } else if (line.startsWith('DA:') && line.endsWith(',0')) {
      final number = line.substring('DA:'.length, line.length - ',0'.length);
      (result[path] ??= {}).add(int.parse(number));
    }
  }
  return result;
}

String _real(String directory) =>
    Directory(directory).resolveSymbolicLinksSync();
