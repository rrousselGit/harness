import 'dart:io';

/// The lines of the Dart files in `lib/` of [directory] that were added or
/// changed since its branch forked from [base], by path relative to
/// [directory].
///
/// Changes that are not committed count too, and so do new files.
Future<Map<String, Set<int>>> changedLines(
  String directory, {
  String base = 'origin/main',
}) async {
  Future<String> git(List<String> args) async {
    final result = await Process.run('git', args, workingDirectory: directory);
    if (result.exitCode == 0) return result.stdout as String;
    throw ProcessException('git', args, '${result.stderr}', result.exitCode);
  }

  final fork = (await git(['merge-base', base, 'HEAD'])).trim();
  final diff = await git([
    ...['diff', '--unified=0', '--no-ext-diff', '--no-color', '--no-renames'],
    ...['--dst-prefix=b/', '--relative', fork, '--', 'lib/*.dart'],
  ]);
  final result = <String, Set<int>>{};
  // Either the path of a file, or the first line and the count of a change.
  final header = RegExp(
    r'^(?:\+\+\+ b/(.+)|@@ -\S+ \+(\d+)(?:,(\d+))? @@.*)$',
    multiLine: true,
  );
  var path = '';
  for (final match in header.allMatches(diff)) {
    path = match[1] ?? path;
    if (match[2] case final first?) {
      final lines = result[path] ??= {};
      for (var i = 0; i < int.parse(match[3] ?? '1'); i++) {
        lines.add(int.parse(first) + i);
      }
    }
  }

  final untracked = await git([
    ...['ls-files', '--others', '--exclude-standard', '-z', '--', 'lib/*.dart'],
  ]);
  for (final path in untracked.split('\x00')..removeLast()) {
    final count = File('$directory/$path').readAsLinesSync().length;
    result[path] = {for (var line = 1; line <= count; line++) line};
  }
  return result..removeWhere((path, lines) => lines.isEmpty);
}
