import 'dart:convert';
import 'dart:io';

import 'package:dart_mutant/dart_mutant.dart' as dart_mutant;

import 'changed_lines.dart';

/// Checks that the tests of [directory] notice when a line of `lib/` that
/// changed since [base] breaks (see [changedLines]).
///
/// Each of these lines is changed in one small place at a time, a mutant, and
/// the test of its file must then fail. Files without a test are skipped.
///
/// Returns 0 when no mutant survives. [mutator] is replaced in tests, as running
/// the mutants is slow.
Future<int> checkMutation(
  String directory, {
  String base = 'origin/main',
  Future<int> Function(List<String> args, dart_mutant.Io io) mutator =
      dart_mutant.run,
}) async {
  if (!Directory('$directory/test').existsSync()) return 0;
  final lines = await changedLines(directory, base: base);
  lines.removeWhere((path, _) => !File(_testOf(directory, path)).existsSync());

  final problems = <String>[];
  Future<int> mutate(List<String> options) {
    problems.clear();
    return mutator([
      ...['run', '--dir', directory, ...options],
      ...['--report', '$directory/.dart_tool/harness/mutation.json'],
      ...lines.keys,
    ], dart_mutant.Io(out: (_) {}, err: problems.add));
  }

  var code = 0;
  if (lines.isNotEmpty) {
    // dart_mutant only takes files, not lines. No mutant is in this part of
    // them, so this lists the mutants without running any.
    code = await mutate(['--force', '--shard', '1000000/1000000']);
    if (code == 0) {
      final state = File('$directory/.dart_tool/dart_mutant/incremental.json');
      state.writeAsStringSync(keepMutantsOn(lines, state.readAsStringSync()));
      code = await mutate(['--jobs', '${Platform.numberOfProcessors}']);
    }
  }
  stdout.writeln('${code == 0 ? 'ok  ' : 'FAIL'} mutation');
  if (code != 0) stdout.writeln('${problems.join('\n')}\n');
  return code;
}

String _testOf(String directory, String path) {
  final name = path.substring('lib/'.length, path.length - '.dart'.length);
  return '$directory/test/${name}_test.dart';
}

/// Marks the mutants that are on none of [lines] as done in [state], the
/// `incremental.json` of dart_mutant, so that it does not run them.
///
/// [lines] are by path, as [changedLines] returns them.
String keepMutantsOn(Map<String, Set<int>> lines, String state) {
  final json = jsonDecode(state) as Map<String, dynamic>;
  final files = json['files'] as Map<String, dynamic>;
  for (final MapEntry(key: path, value: file) in files.entries) {
    final source = file['input']['source'] as String;
    int lineOf(int offset) => source.substring(0, offset).split('\n').length;

    for (final mutant in file['mutants'] as List) {
      if (mutant['status'] != 'Pending') continue;
      final first = lineOf(mutant['offset'] as int);
      final last = lineOf(mutant['end'] as int);
      if (lines[path]!.any((line) => first <= line && line <= last)) continue;
      // It has no status for a mutant that is left out.
      mutant['status'] = 'CompileError';
      mutant['reason'] = 'On no changed line';
    }
  }
  return jsonEncode(json);
}
