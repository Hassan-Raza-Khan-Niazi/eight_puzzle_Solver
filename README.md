# 8-Puzzle Solver: A* Search with Manhattan Distance

![Team logo](assets/icon/team_logo.webp)

**Team:** Hassan Niazi, Kumail Abbas, Khizar Bhutto

A Flutter app that solves the classic 8-puzzle optimally with **A\* search** and
the **Manhattan-distance heuristic**, then animates the solution step by step.
Built for the AI Lab course project.

> **Problem.** Slide the numbered tiles of a 3x3 board into the order
> `1 2 3 / 4 5 6 / 7 8 _` using the fewest moves.

## Features

- **Optimal solver**: A* with the Manhattan heuristic; the solution is always a shortest one.
- **Play it yourself**: tap a tile next to the blank to slide it.
- **Solve button**: runs A* in a background isolate (UI never freezes) and plays the path.
- **Enter any board**: type nine digits (`0` = blank), for example `867254301`.
- **Unsolvable detection**: boards with an odd inversion count are rejected instantly.
- **Live stats**: moves made, current Manhattan distance, optimal length, nodes expanded.
- **Playback controls**: speed slider and Stop button; take over by hand at any time.
- **Polish**: sliding tiles, shake on illegal tap, green tiles when in place, confetti on win, haptics, screen-reader labels.

## How it works

A\* keeps an open list ordered by `f(n) = g(n) + h(n)`:

| Term | Meaning |
|------|---------|
| `g(n)` | moves made from the start to reach board `n` |
| `h(n)` | Manhattan distance: for every tile, `|row - goalRow| + |col - goalCol|`, summed (blank ignored) |

Implementation notes ([lib/puzzle_solver.dart](lib/puzzle_solver.dart)):

- **Admissible and consistent heuristic.** Each move shifts one tile by one cell, so
  `h` never overestimates and never drops by more than 1 per move. The first time A*
  pops the goal, the path is optimal.
- **Solvability test first.** A board is solvable iff its inversion count is even
  (181,440 of 362,880 boards). This avoids exhausting the whole reachable space on bad input.
- **Closed set via best-g map.** Each board is packed into a single base-9 `int`;
  a state is re-queued only if a cheaper path to it is found, and stale queue entries are skipped.
- **Tie-break** on equal `f` prefers the deeper node, which reaches the goal sooner.
- Worst case is 31 moves (two such boards exist); the state space is at most 181,440 reachable boards.

## Results

Measured on 200 random solvable boards plus the hardest 31-move board
(`8 6 7 / 2 5 4 / 3 _ 1`), all three heuristics returning identical (optimal) move counts:

| Heuristic | Avg nodes expanded | Max nodes expanded | Avg time |
|-----------|-------------------:|-------------------:|---------:|
| h = 0 (uniform cost) | 93,105 | 181,439 | 336 ms |
| Misplaced tiles | 11,489 | 121,537 | 38 ms |
| **Manhattan distance** | **816** | **6,792** | **2 ms** |

Manhattan distance expands about **114x fewer nodes** than blind search on average
and solves the hardest board in ~15 ms (6,792 expanded, 10,474 generated).
Times are from a desktop test run; phones are slower but still well under a second.
The comparison is reproduced by the test `heuristics` in [test/puzzle_solver_test.dart](test/puzzle_solver_test.dart).

## Run it

Requires Flutter 3.29+ (Dart 3.7+); developed on 3.38.

```bash
flutter pub get
flutter run            # pick an Android/iOS device, emulator, Chrome or Windows
flutter test           # 28 tests
flutter analyze        # no issues
flutter build apk --release   # installable Android APK
```

If the `android/`, `ios/` or `web/` folders are missing for your Flutter version,
run `setup.bat` (Windows) or `./setup.sh` (macOS/Linux) once to regenerate them.

## Project layout

```
lib/
  main.dart                 screen, controls, stats, board-entry dialog
  puzzle_solver.dart        A*, heuristics, solvability, board parsing (pure Dart)
  theme.dart                colours
  widgets/puzzle_board.dart board and tile animations
  widgets/confetti.dart     win confetti
test/
  puzzle_solver_test.dart   solver correctness, optimality vs BFS, heuristic comparison
  widget_test.dart          UI flows: board entry, unsolvable board, illegal tap
```

## Testing

- Solution paths are verified move-by-move to be legal and to end at the goal.
- Optimality is checked against an independent breadth-first search on random boards.
- Exactly 181,440 of all 9! permutations pass the solvability test.
- Both known 31-move boards solve in exactly 31 moves.
- Invalid and unsolvable inputs return `null` instead of crashing.

## Possible extensions

4x4 (15-puzzle) with IDA* and linear-conflict heuristic; a step-through view of the open/closed lists; saved best scores.
