/// A* solver for the 8-puzzle.
///
/// A board is a flat, row-major `List<int>` of length 9 holding the digits
/// 0..8, where 0 is the blank:
///
/// ```
/// 1 2 3
/// 4 5 6   ->  [1, 2, 3, 4, 5, 6, 7, 8, 0]
/// 7 8 _
/// ```
library;

import 'package:collection/collection.dart';

/// Goal board: `1 2 3 / 4 5 6 / 7 8 _` (0 = blank).
const List<int> goalState = [1, 2, 3, 4, 5, 6, 7, 8, 0];

/// Side length of the board.
const int boardSize = 3;

/// Number of cells on the board.
const int cellCount = boardSize * boardSize;

/// Heuristics available to [search].
///
/// Only [manhattan] is used by the app. The others exist so the benefit of a
/// good heuristic can be measured (see `test/puzzle_solver_test.dart`).
enum Heuristic {
  /// h = 0. A* degenerates into uniform-cost search (breadth-first here).
  none,

  /// h = number of tiles that are not on their goal cell.
  misplaced,

  /// h = sum of row + column distances of every tile from its goal cell.
  manhattan,
}

/// Outcome of a successful search.
class SolveResult {
  const SolveResult({
    required this.path,
    required this.nodesExpanded,
    required this.nodesGenerated,
    required this.elapsed,
  });

  /// Every board from the start (index 0) to the goal (last index).
  final List<List<int>> path;

  /// Nodes taken off the open list and expanded.
  final int nodesExpanded;

  /// Nodes pushed onto the open list.
  final int nodesGenerated;

  /// Wall-clock search time.
  final Duration elapsed;

  /// Length of the solution in moves.
  int get moves => path.length - 1;
}

/// Sum of each tile's row + column distance from its goal cell.
///
/// Admissible and consistent, so A* with this heuristic is optimal.
int manhattan(List<int> s) {
  int d = 0;
  for (int i = 0; i < cellCount; i++) {
    final v = s[i];
    if (v == 0) continue;
    final g = v - 1;
    d +=
        (i ~/ boardSize - g ~/ boardSize).abs() +
        (i % boardSize - g % boardSize).abs();
  }
  return d;
}

/// Number of tiles (blank excluded) that are not on their goal cell.
int misplacedTiles(List<int> s) {
  int n = 0;
  for (int i = 0; i < cellCount; i++) {
    if (s[i] != 0 && s[i] != goalState[i]) n++;
  }
  return n;
}

int _h(Heuristic h, List<int> s) => switch (h) {
  Heuristic.none => 0,
  Heuristic.misplaced => misplacedTiles(s),
  Heuristic.manhattan => manhattan(s),
};

/// True if [s] is a permutation of 0..8.
bool isValidBoard(List<int> s) {
  if (s.length != cellCount) return false;
  final seen = <int>{};
  for (final v in s) {
    if (v < 0 || v >= cellCount || !seen.add(v)) return false;
  }
  return true;
}

/// Parses a board typed as nine digits, e.g. `"123456780"` or `"1 2 3 4 5 6 7 8 0"`
/// (`_` or `.` also mean the blank). Returns null if it is not a valid board.
List<int>? parseBoard(String text) {
  final cleaned = text.replaceAll(RegExp(r'[\s,]'), '');
  if (cleaned.length != cellCount) return null;
  final board = <int>[];
  for (final ch in cleaned.split('')) {
    final v = (ch == '_' || ch == '.') ? 0 : int.tryParse(ch);
    if (v == null) return null;
    board.add(v);
  }
  return isValidBoard(board) ? board : null;
}

/// A 3x3 board is solvable only if its inversion count is even.
///
/// Half of the 9! = 362,880 boards are solvable (181,440).
bool isSolvable(List<int> s) {
  final t = s.where((v) => v != 0).toList();
  int inv = 0;
  for (int i = 0; i < t.length; i++) {
    for (int j = i + 1; j < t.length; j++) {
      if (t[i] > t[j]) inv++;
    }
  }
  return inv.isEven;
}

/// All boards reachable by sliding one tile into the blank.
List<List<int>> neighbors(List<int> s) {
  final z = s.indexOf(0);
  final r = z ~/ boardSize, c = z % boardSize;
  final out = <List<int>>[];
  for (final d in const [
    [-1, 0],
    [1, 0],
    [0, -1],
    [0, 1],
  ]) {
    final nr = r + d[0], nc = c + d[1];
    if (nr < 0 || nr >= boardSize || nc < 0 || nc >= boardSize) continue;
    final ni = nr * boardSize + nc;
    final n = List<int>.of(s);
    n[z] = n[ni];
    n[ni] = 0;
    out.add(n);
  }
  return out;
}

/// Packs a board into one int (base-9 number) for fast hashing.
int _key(List<int> s) {
  int k = 0;
  for (final v in s) {
    k = k * cellCount + v;
  }
  return k;
}

class _Node {
  _Node(this.state, this.g, this.f, this.parent);
  final List<int> state;
  final int g; // moves made so far
  final int f; // g + h
  final _Node? parent;
}

/// A* search from [start] to [goalState] using [heuristic].
///
/// Returns null if the board is invalid or unsolvable.
SolveResult? search(
  List<int> start, {
  Heuristic heuristic = Heuristic.manhattan,
}) {
  if (!isValidBoard(start) || !isSolvable(start)) return null;

  final sw = Stopwatch()..start();
  final goalKey = _key(goalState);

  // Lowest f first; on a tie prefer the deeper node (larger g), which
  // reaches the goal sooner without losing optimality.
  final open = PriorityQueue<_Node>((a, b) {
    final c = a.f.compareTo(b.f);
    return c != 0 ? c : b.g.compareTo(a.g);
  });
  final bestG = <int, int>{_key(start): 0};
  open.add(_Node(start, 0, _h(heuristic, start), null));
  int expanded = 0, generated = 1;

  while (open.isNotEmpty) {
    final cur = open.removeFirst();
    final curKey = _key(cur.state);
    if (cur.g > bestG[curKey]!) continue; // stale queue entry

    if (curKey == goalKey) {
      final path = <List<int>>[];
      for (_Node? n = cur; n != null; n = n.parent) {
        path.add(n.state);
      }
      return SolveResult(
        path: path.reversed.toList(growable: false),
        nodesExpanded: expanded,
        nodesGenerated: generated,
        elapsed: sw.elapsed,
      );
    }

    expanded++;
    for (final n in neighbors(cur.state)) {
      final key = _key(n);
      final g = cur.g + 1;
      final known = bestG[key];
      if (known == null || g < known) {
        bestG[key] = g;
        open.add(_Node(n, g, g + _h(heuristic, n), cur));
        generated++;
      }
    }
  }
  return null; // unreachable for a valid, solvable board
}

/// A* with the Manhattan-distance heuristic.
///
/// Top-level with a single argument so it can run in a background isolate
/// through `compute()`. Returns null if the board cannot be solved.
SolveResult? solve(List<int> start) => search(start);
