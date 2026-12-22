import 'dart:collection';
import 'dart:math';

import 'package:eight_puzzle/puzzle_solver.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

/// Reference solver: plain BFS gives the true shortest distance.
int bfsDistance(List<int> start) {
  final seen = <String>{start.join()};
  final queue = Queue<(List<int>, int)>()..add((start, 0));
  while (queue.isNotEmpty) {
    final (s, d) = queue.removeFirst();
    if (listEquals(s, goalState)) return d;
    for (final n in neighbors(s)) {
      if (seen.add(n.join())) queue.add((n, d + 1));
    }
  }
  throw StateError('unreachable');
}

/// Random solvable board made by walking away from the goal.
List<int> scramble(Random rng, int steps) {
  var s = List.of(goalState);
  for (int i = 0; i < steps; i++) {
    final opts = neighbors(s);
    s = opts[rng.nextInt(opts.length)];
  }
  return s;
}

/// True if [b] differs from [a] by exactly one tile sliding into the blank.
bool isLegalMove(List<int> a, List<int> b) =>
    neighbors(a).any((n) => listEquals(n, b));

void main() {
  group('manhattan', () {
    test('goal has distance 0', () => expect(manhattan(goalState), 0));

    test('one tile away has distance 1', () {
      expect(manhattan([1, 2, 3, 4, 5, 6, 7, 0, 8]), 1);
    });

    test('ignores the blank', () {
      expect(manhattan([0, 1, 2, 3, 4, 5, 6, 7, 8]), 12);
    });
  });

  group('isSolvable', () {
    test('goal is solvable', () => expect(isSolvable(goalState), isTrue));

    test('swapping two tiles makes it unsolvable', () {
      expect(isSolvable([2, 1, 3, 4, 5, 6, 7, 8, 0]), isFalse);
    });

    test('exactly half of all 9! boards are solvable', () {
      int solvable = 0;
      void permute(List<int> a, int k) {
        if (k == a.length) {
          if (isSolvable(a)) solvable++;
          return;
        }
        for (int i = k; i < a.length; i++) {
          final t = a[k];
          a[k] = a[i];
          a[i] = t;
          permute(a, k + 1);
          a[i] = a[k];
          a[k] = t;
        }
      }

      permute(List.of(goalState), 0);
      expect(solvable, 181440);
    });
  });

  group('neighbors', () {
    test('corner blank has 2 moves', () {
      expect(neighbors(goalState), hasLength(2));
    });

    test('centre blank has 4 moves', () {
      expect(neighbors([1, 2, 3, 4, 0, 5, 6, 7, 8]), hasLength(4));
    });

    test('edge blank has 3 moves', () {
      expect(neighbors([1, 0, 2, 3, 4, 5, 6, 7, 8]), hasLength(3));
    });

    test('does not mutate its input', () {
      final s = List.of(goalState);
      neighbors(s);
      expect(s, goalState);
    });
  });

  group('parseBoard / isValidBoard', () {
    test('accepts plain digits and separators', () {
      expect(parseBoard('123456780'), goalState);
      expect(parseBoard('1 2 3\n4 5 6\n7 8 _'), goalState);
      expect(parseBoard('1,2,3,4,5,6,7,8,.'), goalState);
    });

    test('rejects bad input', () {
      expect(parseBoard(''), isNull);
      expect(parseBoard('12345678'), isNull); // too short
      expect(parseBoard('1234567800'), isNull); // too long
      expect(parseBoard('112345670'), isNull); // duplicate
      expect(parseBoard('12345678x'), isNull); // not a digit
      expect(parseBoard('123456789'), isNull); // 9 is out of range
    });

    test('isValidBoard checks length, range and uniqueness', () {
      expect(isValidBoard(goalState), isTrue);
      expect(isValidBoard([1, 2, 3]), isFalse);
      expect(isValidBoard([1, 1, 3, 4, 5, 6, 7, 8, 0]), isFalse);
      expect(isValidBoard([1, 2, 3, 4, 5, 6, 7, 8, 9]), isFalse);
    });
  });

  group('solve', () {
    test('already solved needs 0 moves', () {
      final r = solve(List.of(goalState))!;
      expect(r.moves, 0);
      expect(r.path, [goalState]);
    });

    test('one move from goal', () {
      expect(solve([1, 2, 3, 4, 5, 6, 7, 0, 8])!.moves, 1);
    });

    test('unsolvable board returns null', () {
      expect(solve([2, 1, 3, 4, 5, 6, 7, 8, 0]), isNull);
    });

    test('invalid board returns null instead of crashing', () {
      expect(solve([1, 2, 3]), isNull);
      expect(solve([1, 1, 1, 1, 1, 1, 1, 1, 0]), isNull);
    });

    test('hardest boards need 31 moves', () {
      expect(solve([8, 6, 7, 2, 5, 4, 3, 0, 1])!.moves, 31);
      expect(solve([6, 4, 7, 8, 5, 0, 3, 2, 1])!.moves, 31);
    });

    test('does not mutate the start board', () {
      final start = [8, 6, 7, 2, 5, 4, 3, 0, 1];
      final copy = List.of(start);
      solve(start);
      expect(start, copy);
    });

    test('path is a legal sequence of moves from start to goal', () {
      final rng = Random(1);
      for (int i = 0; i < 25; i++) {
        final start = scramble(rng, 40);
        final r = solve(start)!;
        expect(r.path.first, start);
        expect(r.path.last, goalState);
        for (int k = 1; k < r.path.length; k++) {
          expect(
            isLegalMove(r.path[k - 1], r.path[k]),
            isTrue,
            reason: 'illegal step $k from $start',
          );
        }
      }
    });

    test('solutions are optimal (matches BFS on random boards)', () {
      final rng = Random(7);
      for (int i = 0; i < 40; i++) {
        final start = scramble(rng, 50);
        expect(
          solve(start)!.moves,
          bfsDistance(start),
          reason: 'not optimal for $start',
        );
      }
    });

    test('reports search statistics', () {
      final r = solve([8, 6, 7, 2, 5, 4, 3, 0, 1])!;
      expect(r.nodesExpanded, greaterThan(0));
      expect(r.nodesGenerated, greaterThanOrEqualTo(r.nodesExpanded));
    });
  });

  group('heuristics', () {
    // A good heuristic must prune the search without losing optimality.
    test('Manhattan <= misplaced <= none in nodes expanded', () {
      final start = [8, 6, 7, 2, 5, 4, 3, 0, 1];
      final man = search(start, heuristic: Heuristic.manhattan)!;
      final mis = search(start, heuristic: Heuristic.misplaced)!;
      final none = search(start, heuristic: Heuristic.none)!;

      expect(man.moves, 31);
      expect(mis.moves, 31);
      expect(none.moves, 31);

      expect(man.nodesExpanded, lessThan(mis.nodesExpanded));
      expect(mis.nodesExpanded, lessThan(none.nodesExpanded));
    });
  });
}
