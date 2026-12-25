import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A comment whose replies grow out of a line, each arriving as the line
/// reaches it.
class ReplyThread extends StatelessWidget {
  /// Creates a thread.
  const ReplyThread({
    super.key,
    required this.root,
    required this.replies,
    required this.open,
    required this.onOpenChanged,
    this.indent = 34,
    this.lineX = 18,
    this.elbow = 26,
    this.lineColor,
    this.lineWidth = 2,
    this.perReply = const Duration(milliseconds: 170),
    this.showLabel,
    this.hideLabel = 'Hide replies',
  });

  /// The comment that started it.
  final Widget root;

  /// Replies, oldest first.
  final List<Widget> replies;

  /// Whether the replies are on show.
  final bool open;

  /// Called with the opposite of [open].
  final ValueChanged<bool> onOpenChanged;

  /// Space to the left of the replies.
  final double indent;

  /// Distance of the line from the left edge, usually the middle of an avatar.
  final double lineX;

  /// Distance from the top of a reply to where the line meets it.
  final double elbow;

  /// Line colour.
  final Color? lineColor;

  /// Line width.
  final double lineWidth;

  /// Time the line takes to reach one more reply.
  final Duration perReply;

  /// Label that opens the thread. Defaults to the number of replies.
  final String? showLabel;

  /// Label that closes the thread.
  final String hideLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = replies.length;
    final line = lineColor ?? scheme.onSurface.withValues(alpha: 0.2);
    final time =
        perReply * (n < 1 ? 1 : (n > 6 ? 6 : n)) +
        const Duration(milliseconds: 160);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        root,
        TweenAnimationBuilder<double>(
          tween: Tween(end: open ? 1 : 0),
          duration: Motion.duration(context, open ? time : time * 0.7),
          builder: (context, t, _) => t == 0
              ? const SizedBox(width: double.infinity)
              : ExcludeSemantics(
                  excluding: !open,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, reply) in replies.indexed)
                        _branch(i, reply, t, line),
                    ],
                  ),
                ),
        ),
        if (n > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => onOpenChanged(!open),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: Motion.duration(
                  context,
                  const Duration(milliseconds: 280),
                ),
                curve: MotionCurves.move,
                child: const Icon(Icons.expand_more_rounded, size: 20),
              ),
              label: Text(
                open
                    ? hideLabel
                    : showLabel ?? '$n ${n == 1 ? 'reply' : 'replies'}',
              ),
            ),
          ),
      ],
    );
  }

  Widget _branch(int i, Widget reply, double t, Color line) {
    final n = replies.length;
    // Rows overlap in time, so the line never waits.
    final from = i / (n + 1);
    final own = ((t - from) / (2 / (n + 1))).clamp(0.0, 1.0);
    final grow = Curves.easeOutCubic.transform(own);
    final show = Curves.easeOut.transform(((own - 0.35) / 0.65).clamp(0, 1));
    return ClipRect(
      child: Align(
        alignment: Alignment.topLeft,
        heightFactor: grow,
        child: CustomPaint(
          painter: _LinePainter(
            t: grow,
            last: i == n - 1,
            x: lineX,
            end: indent,
            elbow: elbow,
            color: line,
            width: lineWidth,
          ),
          child: Padding(
            padding: EdgeInsets.only(left: indent),
            child: Opacity(
              opacity: show,
              child: Transform.translate(
                offset: Offset(-10 * (1 - show), 0),
                child: SizedBox(width: double.infinity, child: reply),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.t,
    required this.last,
    required this.x,
    required this.end,
    required this.elbow,
    required this.color,
    required this.width,
  });

  final double t;
  final bool last;
  final double x;
  final double end;
  final double elbow;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    const r = 10.0;
    final reach = x + (end - 4 - x) * t;
    // One path, so the translucent line has no darker joints.
    final path = Path()
      ..moveTo(x, 0)
      ..lineTo(x, elbow - r)
      ..quadraticBezierTo(x, elbow, x + r < reach ? x + r : reach, elbow)
      ..lineTo(reach, elbow);
    canvas.drawPath(path, pen);
    if (!last) {
      canvas.drawLine(Offset(x, elbow - r), Offset(x, size.height), pen);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.t != t || old.last != last || old.color != color;
}
