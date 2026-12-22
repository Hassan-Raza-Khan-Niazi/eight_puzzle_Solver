import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'puzzle_solver.dart';
import 'welcome_page.dart';
import 'theme.dart';
import 'widgets/confetti.dart';
import 'widgets/puzzle_board.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
  runApp(const PuzzleApp());
}

class PuzzleApp extends StatelessWidget {
  const PuzzleApp({super.key, this.showWelcome = true});

  /// Show the welcome screen (Start Game button) first; tests turn this off.
  final bool showWelcome;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: '8-Puzzle Solver',
    theme: ThemeData(
      colorSchemeSeed: AppColors.board,
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.bg,
    ),
    home:
        showWelcome
            ? Builder(
              builder:
                  (context) => WelcomePage(
                    onStart:
                        () => Navigator.of(context).pushReplacement(
                          PageRouteBuilder<void>(
                            transitionDuration: const Duration(
                              milliseconds: 500,
                            ),
                            pageBuilder: (_, __, ___) => const PuzzlePage(),
                            transitionsBuilder:
                                (_, a, __, child) =>
                                    FadeTransition(opacity: a, child: child),
                          ),
                        ),
                  ),
            )
            : const PuzzlePage(),
  );
}

class PuzzlePage extends StatefulWidget {
  const PuzzlePage({super.key});

  @override
  State<PuzzlePage> createState() => _PuzzlePageState();
}

class _PuzzlePageState extends State<PuzzlePage> {
  final _rng = Random();

  late List<int> _tiles = _randomBoard();
  int _moves = 0;
  bool _searching = false;
  bool _playing = false;
  double _speedMs = 300;
  int _runId = 0; // bump to cancel a running playback
  SolveResult? _last;
  String _status = 'Slide tiles into order, or tap Solve';

  // Animation triggers for child widgets.
  int _shake = 0;
  int _intro = 0;
  int _confetti = 0;

  bool get _solved => listEquals(_tiles, goalState);
  bool get _busy => _searching || _playing;

  /// Random walk from the goal, so every board is solvable.
  List<int> _randomBoard() {
    var s = List.of(goalState);
    List<int>? prev;
    for (int i = 0; i < 60; i++) {
      final opts = neighbors(s).where((n) => !listEquals(n, prev)).toList();
      prev = s;
      s = opts[_rng.nextInt(opts.length)];
    }
    return s;
  }

  void _shuffle() {
    _runId++;
    setState(() {
      _tiles = _randomBoard();
      _moves = 0;
      _last = null;
      _playing = false;
      _intro++;
      _status = 'Slide tiles into order, or tap Solve';
    });
  }

  void _celebrate(String msg) {
    HapticFeedback.mediumImpact();
    setState(() {
      _confetti++;
      _status = msg;
    });
  }

  void _onTileTap(int index) {
    if (_busy || _solved) return;
    final z = _tiles.indexOf(0);
    final sameRow = index ~/ 3 == z ~/ 3 && (index - z).abs() == 1;
    final sameCol = (index - z).abs() == 3;
    if (!sameRow && !sameCol) {
      HapticFeedback.lightImpact();
      setState(() => _shake++);
      return;
    }
    final next =
        List.of(_tiles)
          ..[z] = _tiles[index]
          ..[index] = 0;
    setState(() {
      _tiles = next;
      _moves++;
      _status = 'Keep going';
    });
    if (_solved) _celebrate('You solved it in $_moves moves!');
  }

  Future<void> _solve() async {
    if (_solved || _busy) return;
    setState(() {
      _searching = true;
      _status = 'Searching with A*…';
    });

    final sw = Stopwatch()..start();
    final result = await compute(solve, List.of(_tiles));
    sw.stop();
    if (!mounted) return;

    if (result == null) {
      setState(() {
        _searching = false;
        _status = 'This board has no solution';
      });
      return;
    }

    final id = ++_runId;
    setState(() {
      _searching = false;
      _playing = true;
      _last = result;
      _status =
          'Found ${result.moves} moves in '
          '${_formatDuration(result.elapsed)}';
    });

    for (int step = 1; step < result.path.length; step++) {
      await Future.delayed(Duration(milliseconds: _speedMs.round()));
      if (!mounted || id != _runId) return;
      setState(() {
        _tiles = result.path[step];
        _moves++;
      });
    }
    if (!mounted || id != _runId) return;
    setState(() => _playing = false);
    _celebrate('Solved by A* in ${result.moves} moves!');
  }

  void _stop() {
    _runId++;
    setState(() {
      _playing = false;
      _status = 'Stopped. Continue by hand or tap Solve again';
    });
  }

  static String _formatDuration(Duration d) =>
      d.inMilliseconds >= 1
          ? '${d.inMilliseconds} ms'
          : '${d.inMicroseconds} \u00b5s';

  Future<void> _enterBoard() async {
    final board = await showDialog<List<int>>(
      context: context,
      builder: (_) => _BoardInputDialog(initial: _tiles),
    );
    if (board == null || !mounted) return;
    _runId++;
    setState(() {
      _tiles = board;
      _moves = 0;
      _last = null;
      _playing = false;
      _intro++;
      _status =
          isSolvable(board)
              ? (_solved
                  ? 'That board is already solved'
                  : 'Board set. Tap Solve')
              : 'No solution: this board has an odd number of inversions';
    });
  }

  void _showInfo() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder:
          (context) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: DefaultTextStyle.merge(
                style: const TextStyle(fontSize: 15, height: 1.5),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'How the solver works',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'A* always expands the board with the lowest '
                      'f = g + h.',
                    ),
                    SizedBox(height: 8),
                    Text('\u2022 g = moves made so far'),
                    Text(
                      '\u2022 h = Manhattan distance: rows + columns each '
                      'tile is away from its goal cell',
                    ),
                    SizedBox(height: 8),
                    Text(
                      'h never overestimates the real cost (it is admissible '
                      'and consistent), so the first solution A* finds is '
                      'always a shortest one.',
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Only half of the 362,880 boards are solvable. A board '
                      'with an odd number of inversions has no solution; the '
                      'app detects this before searching.',
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Stats',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text('\u2022 Moves: moves made so far'),
                    Text(
                      '\u2022 Distance: Manhattan distance of the current board',
                    ),
                    Text('\u2022 Optimal: length of the shortest solution'),
                    Text('\u2022 Nodes: boards A* expanded to find it'),
                    SizedBox(height: 16),
                    Text(
                      'Team',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Hassan Niazi \u00b7 Kumail Abbas \u00b7 Khizar Bhutto',
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text(
          '8-Puzzle',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Enter a board',
            onPressed: _busy ? null : _enterBoard,
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'How it works',
            onPressed: _showInfo,
          ),
        ],
      ),
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      _StatChip(label: 'Moves', value: '$_moves'),
                      _StatChip(
                        label: 'Distance',
                        value: '${manhattan(_tiles)}',
                      ),
                      _StatChip(
                        label: 'Optimal',
                        value: _last == null ? '–' : '${_last!.moves}',
                      ),
                      _StatChip(
                        label: 'Nodes',
                        value: _last == null ? '–' : '${_last!.nodesExpanded}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder:
                        (child, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(0, 0.3),
                              end: Offset.zero,
                            ).animate(a),
                            child: child,
                          ),
                        ),
                    child: Text(
                      _status,
                      key: ValueKey(_status),
                      textAlign: TextAlign.center,
                      style: text.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: PuzzleBoard(
                          tiles: _tiles,
                          onTileTap: _onTileTap,
                          shakeTrigger: _shake,
                          introTrigger: _intro,
                          solved: _solved,
                          slideMs: min(220, (_speedMs * 0.8).round()),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.speed,
                        size: 20,
                        semanticLabel: 'Playback speed',
                      ),
                      Expanded(
                        child: Slider(
                          label: '${_speedMs.round()} ms per move',
                          semanticFormatterCallback:
                              (_) =>
                                  'Playback delay ${_speedMs.round()} milliseconds',
                          min: 80,
                          max: 800,
                          value: 880 - _speedMs, // right = faster
                          onChanged: (v) => setState(() => _speedMs = 880 - v),
                        ),
                      ),
                      Text('${_speedMs.round()} ms', style: text.bodySmall),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _searching ? null : _shuffle,
                          icon: const Icon(Icons.shuffle),
                          label: const Text('Shuffle'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child:
                            _playing
                                ? FilledButton.tonalIcon(
                                  onPressed: _stop,
                                  icon: const Icon(Icons.stop),
                                  label: const Text('Stop'),
                                )
                                : FilledButton.icon(
                                  onPressed:
                                      _searching || _solved ? null : _solve,
                                  icon:
                                      _searching
                                          ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                          : const Icon(Icons.auto_fix_high),
                                  label: const Text('Solve'),
                                ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(child: ConfettiOverlay(trigger: _confetti)),
        ],
      ),
    );
  }
}

/// Small stat box; the number pops when it changes.
class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder:
                  (child, a) => ScaleTransition(scale: a, child: child),
              child: Text(
                value,
                key: ValueKey(value),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.board,
                ),
              ),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog for typing a custom board as nine digits (0 or _ = blank).
class _BoardInputDialog extends StatefulWidget {
  const _BoardInputDialog({required this.initial});
  final List<int> initial;

  @override
  State<_BoardInputDialog> createState() => _BoardInputDialogState();
}

class _BoardInputDialogState extends State<_BoardInputDialog> {
  late final _controller = TextEditingController(text: widget.initial.join());
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final board = parseBoard(_controller.text);
    if (board == null) {
      setState(
        () =>
            _error =
                'Enter each digit 0-8 exactly once '
                '(0 is the blank), e.g. 123456780',
      );
      return;
    }
    Navigator.pop(context, board);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Enter a board'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Type the nine tiles row by row. Use 0 for the blank.'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 9,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-8]')),
            ],
            style: const TextStyle(fontSize: 22, letterSpacing: 4),
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: 'Board',
              hintText: '123456780',
              errorText: _error,
              errorMaxLines: 3,
            ),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Set board')),
      ],
    );
  }
}
