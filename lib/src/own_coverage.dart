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
    merged.formatLcov(resolver, reportOn: ['$directory/lib']),
  );
}
