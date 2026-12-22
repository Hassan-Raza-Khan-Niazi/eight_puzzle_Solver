import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// 3x3 board. Tiles slide, pop in on shuffle, shake on a wrong tap,
/// turn green when in place, and the board pulses when solved.
class PuzzleBoard extends StatefulWidget {
  const PuzzleBoard({
    super.key,
    required this.tiles,
    required this.onTileTap,
    this.shakeTrigger = 0,
    this.introTrigger = 0,
    this.solved = false,
    this.slideMs = 220,
  });

  final List<int> tiles;
  final ValueChanged<int> onTileTap;
  final int shakeTrigger;
  final int introTrigger;
  final bool solved;
  final int slideMs;

  @override
  State<PuzzleBoard> createState() => _PuzzleBoardState();
}

class _PuzzleBoardState extends State<PuzzleBoard>
    with TickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didUpdateWidget(PuzzleBoard old) {
    super.didUpdateWidget(old);
    if (widget.shakeTrigger != old.shakeTrigger) _shake.forward(from: 0);
    if (widget.introTrigger != old.introTrigger) _intro.forward(from: 0);
    if (widget.solved && !old.solved) _pulse.forward(from: 0);
  }

  /// A swipe on tile [i] moves it only if the blank is next to it in the
  /// swiped direction ([dir] is a unit step: +-1 column or +-1 row).
  void _swipe(int i, Offset dir) {
    final r = i ~/ 3 + dir.dy.toInt();
    final c = i % 3 + dir.dx.toInt();
    if (r < 0 || r > 2 || c < 0 || c > 2) return;
    if (widget.tiles[r * 3 + c] == 0) widget.onTileTap(i);
  }

  @override
  void dispose() {
    _shake.dispose();
    _intro.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: AnimatedBuilder(
        animation: Listenable.merge([_shake, _pulse]),
        builder: (context, child) {
          final dx = sin(_shake.value * pi * 6) * 12 * (1 - _shake.value);
          final scale = 1 + sin(_pulse.value * pi) * 0.06;
          return Transform.translate(
            offset: Offset(dx, 0),
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.board,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color:
                    widget.solved
                        ? AppColors.tileCorrect.withValues(alpha: 0.7)
                        : Colors.black.withValues(alpha: 0.25),
                blurRadius: widget.solved ? 30 : 14,
                spreadRadius: widget.solved ? 4 : 0,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, c) {
              final cell = c.maxWidth / 3;
              return Stack(
                children: [
                  // Empty slots behind the tiles.
                  for (int i = 0; i < 9; i++)
                    Positioned(
                      left: (i % 3) * cell,
                      top: (i ~/ 3) * cell,
                      width: cell,
                      height: cell,
                      child: Container(
                        margin: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.cell,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  // Tiles, keyed by number so they slide to new spots.
                  for (int i = 0; i < 9; i++)
                    if (widget.tiles[i] != 0)
                      AnimatedPositioned(
                        key: ValueKey(widget.tiles[i]),
                        duration: Duration(milliseconds: widget.slideMs),
                        curve: Curves.easeOutBack,
                        left: (i % 3) * cell,
                        top: (i ~/ 3) * cell,
                        width: cell,
                        height: cell,
                        child: _PopIn(
                          controller: _intro,
                          order: widget.tiles[i] - 1,
                          child: _Tile(
                            value: widget.tiles[i],
                            correct: widget.tiles[i] - 1 == i,
                            fontSize: cell * 0.4,
                            onTap: () => widget.onTileTap(i),
                            onSwipe: (dir) => _swipe(i, dir),
                          ),
                        ),
                      ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Staggered elastic pop-in, replayed on every shuffle.
class _PopIn extends StatelessWidget {
  const _PopIn({
    required this.controller,
    required this.order,
    required this.child,
  });
  final AnimationController controller;
  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = order * 0.06;
    final curve = Interval(start, start + 0.55, curve: Curves.elasticOut);
    return AnimatedBuilder(
      animation: controller,
      builder:
          (context, child) => Transform.scale(
            scale: curve.transform(controller.value).clamp(0.0, 1.3),
            child: child,
          ),
      child: child,
    );
  }
}

class _Tile extends StatefulWidget {
  const _Tile({
    required this.value,
    required this.correct,
    required this.fontSize,
    required this.onTap,
    required this.onSwipe,
  });
  final int value;
  final bool correct;
  final double fontSize;
  final VoidCallback onTap;
  final ValueChanged<Offset> onSwipe;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  bool _pressed = false;

  static const _swipeThreshold = 14.0;
  Offset _drag = Offset.zero;
  bool _swiped = false;

  void _setPressed(bool v) => setState(() => _pressed = v);

  void _onPanUpdate(DragUpdateDetails d) {
    if (_swiped) return;
    _drag += d.delta;
    if (_drag.distance < _swipeThreshold) return;
    _swiped = true; // one move per swipe
    final horizontal = _drag.dx.abs() > _drag.dy.abs();
    widget.onSwipe(
      horizontal ? Offset(_drag.dx.sign, 0) : Offset(0, _drag.dy.sign),
    );
  }

  void _resetDrag() {
    _drag = Offset.zero;
    _swiped = false;
    if (_pressed) _setPressed(false);
  }

  @override
  Widget build(BuildContext context) {
    final face = widget.correct ? AppColors.tileCorrect : AppColors.tile;
    final shade =
        widget.correct ? AppColors.tileCorrectShade : AppColors.tileShade;
    return Semantics(
      button: true,
      label: 'Tile ${widget.value}${widget.correct ? ', in place' : ''}',
      child: GestureDetector(
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        onPanUpdate: _onPanUpdate,
        onPanEnd: (_) => _resetDrag(),
        onPanCancel: _resetDrag,
        child: AnimatedScale(
          scale: _pressed ? 0.88 : 1,
          duration: const Duration(milliseconds: 100),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: face,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: shade, offset: const Offset(0, 5))],
            ),
            alignment: Alignment.center,
            child: Text(
              '${widget.value}',
              style: TextStyle(
                fontSize: widget.fontSize,
                fontWeight: FontWeight.w800,
                color: AppColors.tileText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
