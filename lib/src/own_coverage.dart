import 'dart:io';

import 'package:coverage/coverage.dart';
import 'package:path/path.dart' as p;

/// Merges what `dart test --coverage=coverage/suites` wrote for each test file
/// of [directory] into `coverage/lcov.info`.
///
/// Only `test/**/x_test.dart` covers the lines of `lib/**/x.dart`, and
/// `test/bin/x_test.dart` those of `bin/x.dart`. Lines that only other tests
/// run are listed as not covered, as nothing checks them.
Future<void> writeOwnCoverage(String directory) async {
  final resolver = await Resolver.create(packagePath: directory);
  final merged = <String, HitMap>{};
  final suites = Directory('$directory/coverage/suites');
  for (final file in suites.listSync(recursive: true).whereType<File>()) {
    final test = _relative(file.path, suites.path);
    final hits = await HitMap.parseFiles([file]);
    for (final MapEntry(key: source, value: hitMap) in hits.entries) {
      final resolved = resolver.resolve(source);
      if (resolved == null) continue;
      // The resolver follows symbolic links.
      final path = _relative(resolved, _real(directory));
      if (!path.startsWith(RegExp('(lib|bin)/'))) continue;

      final tested = path.replaceFirst('lib/', '');
      if (test != 'test/${p.withoutExtension(tested)}_test.dart.vm.json') {
        hitMap.lineHits.updateAll((line, hits) => 0);
      }
      merged.merge({source: hitMap});
    }
  }
  File(
    '$directory/coverage/lcov.info',
  ).writeAsStringSync(merged.formatLcov(resolver));
}

/// The lines that `coverage/lcov.info` of [directory] lists as not covered, by
/// path relative to [directory].
Map<String, Set<int>> uncoveredLines(String directory) {
  final result = <String, Set<int>>{};
  var path = '';
  final report = File('$directory/coverage/lcov.info');
  for (final line in report.readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      path = _relative(line.substring('SF:'.length), _real(directory));
    } else if (line.startsWith('DA:') && line.endsWith(',0')) {
      final number = line.substring('DA:'.length, line.length - ',0'.length);
      (result[path] ??= {}).add(int.parse(number));
    }
  }
  return result;
}

String _real(String directory) =>
    Directory(directory).resolveSymbolicLinksSync();

/// [path] from [directory], separated by `/`.
String _relative(String path, String directory) =>
    p.url.joinAll(p.split(p.relative(path, from: directory)));
