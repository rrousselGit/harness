import 'dart:convert';
import 'dart:io';

import 'package:dart_mutant/dart_mutant.dart';
import 'package:harness/src/mutation.dart';
import 'package:test/test.dart';

void main() {
  group('checkMutation', () {
    late Directory directory;
    late List<List<String>> runs;
    late String output;
    late String state;
    void write(String path, String content) => File('${directory.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
    void git(List<String> args) {
      final result = Process.runSync(
        'git',
        args,
        workingDirectory: directory.path,
      );
      expect(result.exitCode, 0, reason: '${result.stderr}');
    }

    /// The result when dart_mutant exits with [codes], one for each run.
    ///
    /// The real one is run by `test/bin/harness_test.dart`.
    Future<int> check(List<int> codes, {String? base}) {
      runs = [];
      final stdout = _Stdout();
      Future<int> mutator(List<String> args, Io io) async {
        runs.add(args);
        if (runs.length == 2)
          state = File(
            '${directory.path}/.dart_tool/dart_mutant/incremental.json',
          ).readAsStringSync();
        io.out('progress');
        io.err('problem of run ${runs.length}');
        io.err('details');
        write(
          '.dart_tool/dart_mutant/incremental.json',
          jsonEncode({
            'files': {
              'lib/src/a.dart': {
                'input': {'source': '1\n2\n'},
                'mutants': [
                  {'offset': 0, 'end': 1, 'status': 'Pending'},
                ],
              },
            },
          }),
        );
        return codes[runs.length - 1];
      }

      return IOOverrides.runZoned(stdout: () => stdout, () async {
        final code = base == null
            ? await checkMutation(directory.path, mutator: mutator)
            : await checkMutation(directory.path, base: base, mutator: mutator);
        output = '${stdout.buffer}';
        return code;
      });
    }

    setUp(() {
      directory = Directory.systemTemp.createTempSync('harness');
      addTearDown(() => directory.deleteSync(recursive: true));
    });

    test('passes without tests', () async {
      expect(await check([]), 0);
      expect(output, isEmpty);
    });

    group('in a branch', () {
      setUp(() {
        write('.gitignore', '.dart_tool/\n');
        write('lib/src/a.dart', '1\n2\n');
        write('test/src/a_test.dart', '');
        git(['init', '--quiet', '--initial-branch=other']);
        git(['add', '.']);
        git([
          ...['-c', 'user.name=a', '-c', 'user.email=a@example.com'],
          ...['commit', '--quiet', '--message=a'],
        ]);
        git(['update-ref', 'refs/remotes/origin/main', 'HEAD']);
      });

      test('runs nothing when no line changed', () async {
        expect(await check([]), 0);
        expect(runs, isEmpty);
        expect(output, 'ok   mutation\n');
      });

      test('skips the files without a test', () async {
        write('lib/b.dart', '1\n');
        expect(await check([]), 0);
        expect(runs, isEmpty);
      });

      test('lists the mutants, then runs those on changed lines', () async {
        write('lib/src/a.dart', '1\ntwo\n');
        expect(await check([0, 0], base: 'other'), 0);
        expect(output, 'ok   mutation\n');

        List<String> run(List<String> options) => [
          ...['run', '--dir', directory.path, ...options, '--report'],
          ...[
            '${directory.path}/.dart_tool/harness/mutation.json',
            'lib/src/a.dart',
          ],
        ];
        expect(runs, [
          run(['--force', '--shard', '1000000/1000000']),
          run(['--jobs', '${Platform.numberOfProcessors}']),
        ]);
        expect(state, contains('On no changed line'));
      });

      test('fails when a mutant survives', () async {
        write('lib/src/a.dart', '1\ntwo\n');
        expect(await check([0, 1]), 1);
        expect(output, 'FAIL mutation\nproblem of run 2\ndetails\n\n');
      });

      test('fails when the mutants cannot be listed', () async {
        write('lib/src/a.dart', '1\ntwo\n');
        expect(await check([2]), 2);
        expect(output, 'FAIL mutation\nproblem of run 1\ndetails\n\n');
      });
    });
  });

  group('keepMutantsOn', () {
    /// The mutants left to run of `aa\nbb\ncc\n` when [lines] changed.
    List<String> kept(Set<int> lines, {String status = 'Pending'}) {
      Map<String, Object> mutant(String id, int offset, int end) => {
        'id': id,
        'offset': offset,
        'end': end,
        'status': status,
      };
      final state = keepMutantsOn(
        {'lib/a.dart': lines},
        jsonEncode({
          'files': {
            'lib/a.dart': {
              'input': {'source': 'aa\nbb\ncc\n'},
              'mutants': [
                mutant('a', 0, 2),
                mutant('b', 3, 5),
                mutant('bc', 4, 7),
              ],
            },
          },
        }),
      );
      return [
        for (final mutant
            in jsonDecode(state)['files']['lib/a.dart']['mutants'] as List)
          if (mutant['status'] == status) mutant['id'] as String,
      ];
    }

    test('keeps the mutants that a changed line is in', () {
      expect(kept({1}), ['a']);
      expect(kept({2}), ['b', 'bc']);
      expect(kept({3}), ['bc']);
      expect(kept({4}), isEmpty);
    });

    test('leaves the mutants that have a result', () {
      expect(kept({4}, status: 'Killed'), ['a', 'b', 'bc']);
    });

    test('says why a mutant is left out', () {
      final state = keepMutantsOn(
        {'lib/a.dart': {}},
        jsonEncode({
          'files': {
            'lib/a.dart': {
              'input': {'source': 'a'},
              'mutants': [
                {'offset': 0, 'end': 1, 'status': 'Pending'},
              ],
            },
          },
        }),
      );
      expect(jsonDecode(state)['files']['lib/a.dart']['mutants'], [
        {
          'offset': 0,
          'end': 1,
          'status': 'CompileError',
          'reason': 'On no changed line',
        },
      ]);
    });
  });
}

final class _Stdout implements Stdout {
  final buffer = StringBuffer();

  @override
  void writeln([Object? object = '']) => buffer.writeln(object);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
