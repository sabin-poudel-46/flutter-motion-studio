import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A player in a [Leaderboard].
class LeaderboardEntry {
  /// Creates an entry.
  const LeaderboardEntry({
    required this.id,
    required this.name,
    required this.score,
    this.avatar,
    this.highlighted = false,
  });

  /// Identity across updates.
  final Object id;

  /// Player name.
  final String name;

  /// Score.
  final int score;

  /// Picture, clipped to a circle.
  final Widget? avatar;

  /// Whether this is the user.
  final bool highlighted;
}

/// Rows that overtake one another when scores change.
///
/// A climbing player comes forward and passes over the others, who make room
/// one by one.
class Leaderboard extends StatefulWidget {
  /// Creates a leaderboard. Entries are ranked by score.
  const Leaderboard({
    super.key,
    required this.entries,
    this.rowHeight = 62,
    this.gap = 6,
    this.radius = 18,
    this.color,
    this.highlightColor,
    this.onHighlightColor,
    this.duration = const Duration(milliseconds: 900),
  });

  /// Players in any order.
  final List<LeaderboardEntry> entries;

  /// Row height.
  final double rowHeight;

  /// Space between rows.
  final double gap;

  /// Corner radius.
  final double radius;

  /// Row colour. Defaults to surface.
  final Color? color;

  /// Row colour of the highlighted player. Defaults to primary.
  final Color? highlightColor;

  /// Text colour on the highlighted row.
  final Color? onHighlightColor;

  /// Length of an overtaking move.
  final Duration duration;

  @override
  State<Leaderboard> createState() => _LeaderboardState();
}

class _LeaderboardState extends State<Leaderboard> {
  late Map<Object, int> _rank = _rankOf(widget.entries);
  Map<Object, int> _change = {};

  static Map<Object, int> _rankOf(List<LeaderboardEntry> entries) {
    final sorted = [...entries.indexed]
      ..sort((a, b) {
        final byScore = b.$2.score.compareTo(a.$2.score);
        return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
      });
    return {for (final (i, e) in sorted.indexed) e.$2.id: i};
  }

  @override
  void didUpdateWidget(Leaderboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _rankOf(widget.entries);
    if (next.entries.every((e) => _rank[e.key] == e.value) &&
        next.length == _rank.length) {
      return;
    }
    _change = {
      for (final e in next.entries) e.key: (_rank[e.key] ?? e.value) - e.value,
    };
    _rank = next;
  }

  @override
  Widget build(BuildContext context) {
    final pitch = widget.rowHeight + widget.gap;
    // Climbers are painted last: they pass over, not through.
    final order = [...widget.entries]
      ..sort((a, b) {
        final byClimb = (_change[a.id] ?? 0).compareTo(_change[b.id] ?? 0);
        return byClimb != 0 ? byClimb : _rank[b.id]!.compareTo(_rank[a.id]!);
      });
    return SizedBox(
      height: math.max(0, widget.entries.length * pitch - widget.gap),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final e in order)
            Positioned(
              key: ValueKey(e.id),
              left: 0,
              right: 0,
              top: 0,
              height: widget.rowHeight,
              child: _LeaderRow(
                entry: e,
                rank: _rank[e.id]!,
                pitch: pitch,
                config: widget,
              ),
            ),
        ],
      ),
    );
  }
}

class _LeaderRow extends StatefulWidget {
  const _LeaderRow({
    required this.entry,
    required this.rank,
    required this.pitch,
    required this.config,
  });
  final LeaderboardEntry entry;
  final int rank;
  final double pitch;
  final Leaderboard config;

  @override
  State<_LeaderRow> createState() => _LeaderRowState();
}

class _LeaderRowState extends State<_LeaderRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: widget.config.duration,
    value: 1,
  );
  late double _from = widget.rank * widget.pitch;
  late int _oldScore = widget.entry.score;
  bool _climbing = false;

  double get _y {
    // Rows that give way wait until the climber is nearly there.
    final curve = _climbing
        ? const Interval(0, 0.85, curve: MotionCurves.move)
        : Interval(
            math.min(0.42, 0.14 + 0.07 * widget.rank),
            1,
            curve: MotionCurves.move,
          );
    return _from +
        (widget.rank * widget.pitch - _from) * curve.transform(_move.value);
  }

  @override
  void didUpdateWidget(_LeaderRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rank == widget.rank &&
        oldWidget.entry.score == widget.entry.score &&
        oldWidget.pitch == widget.pitch) {
      return;
    }
    final t = _move.value;
    final curve = _climbing
        ? const Interval(0, 0.85, curve: MotionCurves.move)
        : Interval(
            math.min(0.42, 0.14 + 0.07 * oldWidget.rank),
            1,
            curve: MotionCurves.move,
          );
    _from =
        _from + (oldWidget.rank * oldWidget.pitch - _from) * curve.transform(t);
    _oldScore = oldWidget.entry.score;
    _climbing = widget.rank < oldWidget.rank;
    _move.duration = widget.config.duration;
    Motion.play(context, _move);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = widget.config;
    final e = widget.entry;
    final back = e.highlighted
        ? c.highlightColor ?? scheme.primary
        : c.color ?? scheme.surface;
    final ink = e.highlighted
        ? c.onHighlightColor ?? scheme.onPrimary
        : scheme.onSurface;
    return Semantics(
      label: '${widget.rank + 1}. ${e.name}',
      value: '${e.score} points',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _move,
        builder: (context, _) {
          final t = _move.value;
          final up = _climbing
              ? math.sin(math.min(1, t / 0.92) * math.pi)
              : 0.0;
          final score =
              (_oldScore +
                      (e.score - _oldScore) *
                          const Interval(
                            0,
                            0.6,
                            curve: Curves.easeOutCubic,
                          ).transform(t))
                  .round();
          return Transform.translate(
            offset: Offset(0, _y),
            child: Transform.scale(
              scale: 1 + 0.035 * up,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: back,
                  borderRadius: BorderRadius.circular(c.radius),
                  boxShadow: up > 0.01
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35 * up),
                            blurRadius: 22 * up,
                            offset: Offset(0, 9 * up),
                          ),
                        ]
                      : null,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      color: ink,
                      fontSize: 16.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 26,
                          child: AnimatedSwitcher(
                            duration: Motion.duration(
                              context,
                              c.duration * 0.5,
                            ),
                            switchInCurve: const Interval(0.4, 1),
                            switchOutCurve: const Interval(0.6, 1),
                            child: Text(
                              '${widget.rank + 1}',
                              key: ValueKey(widget.rank),
                              textScaler: TextScaler.noScaling,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        if (e.avatar != null) ...[
                          ClipOval(
                            child: SizedBox.square(
                              dimension: c.rowHeight * 0.62,
                              child: e.avatar,
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Text(
                            e.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '$score',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
