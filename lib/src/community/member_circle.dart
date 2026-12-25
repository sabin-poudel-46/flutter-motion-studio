import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Someone sitting in a [MemberCircle].
class CircleMember {
  /// Creates a member. [id] keeps their seat as others come and go.
  const CircleMember({
    required this.id,
    required this.name,
    required this.avatar,
  });

  /// Stable identity.
  final Object id;

  /// Used for accessibility.
  final String name;

  /// Picture, clipped to a circle.
  final Widget avatar;
}

/// People around a table. When someone joins, everybody shuffles along to make
/// a place.
class MemberCircle extends StatefulWidget {
  /// Creates a circle of members.
  const MemberCircle({
    super.key,
    required this.members,
    this.center,
    this.size = 260,
    this.avatarSize = 52,
    this.tableColor,
    this.ringColor,
    this.spring,
  });

  /// Members, clockwise from the top.
  final List<CircleMember> members;

  /// Shown in the middle.
  final Widget? center;

  /// Diameter of the circle, avatars included.
  final double size;

  /// Diameter of an avatar.
  final double avatarSize;

  /// Table colour.
  final Color? tableColor;

  /// Ring around each avatar.
  final Color? ringColor;

  /// Spring to use. Defaults to [MotionSprings.bouncy].
  final SpringDescription? spring;

  @override
  State<MemberCircle> createState() => _MemberCircleState();
}

class _MemberCircleState extends State<MemberCircle> {
  late final Set<Object> _first = {for (final m in widget.members) m.id};
  final Map<Object, (CircleMember, double)> _leaving = {};

  double _seat(int i, int n) => n == 0 ? 0 : i / n * 2 * math.pi;

  @override
  void didUpdateWidget(MemberCircle oldWidget) {
    super.didUpdateWidget(oldWidget);
    final here = {for (final m in widget.members) m.id};
    final n = oldWidget.members.length;
    for (final (i, m) in oldWidget.members.indexed) {
      if (!here.contains(m.id)) {
        _leaving[m.id] = (m, _seat(i, n));
        _first.remove(m.id);
      }
    }
    _leaving.removeWhere((id, _) => here.contains(id));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = widget.members.length;
    return Semantics(
      container: true,
      label: '$n ${n == 1 ? 'member' : 'members'}',
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: widget.size - widget.avatarSize * 1.3,
              height: widget.size - widget.avatarSize * 1.3,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.tableColor ?? scheme.surface,
              ),
              child: widget.center,
            ),
            for (final (m, angle) in _leaving.values) _person(m, angle, false),
            for (final (i, m) in widget.members.indexed)
              _person(m, _seat(i, n), true),
          ],
        ),
      ),
    );
  }

  Widget _person(CircleMember m, double angle, bool here) {
    final reach = (widget.size - widget.avatarSize) / 2;
    final spring = widget.spring ?? MotionSprings.bouncy;
    return SpringBuilder(
      key: ValueKey(m.id),
      value: angle,
      spring: MotionSprings.smooth,
      builder: (context, a, child) => SpringBuilder(
        value: here ? 1 : 0,
        from: _first.contains(m.id) ? null : 0,
        spring: here ? spring : MotionSprings.smooth,
        onSettled: () {
          if (!here && mounted) setState(() => _leaving.remove(m.id));
        },
        child: child,
        builder: (context, t, child) => Transform.translate(
          // Pulls up from outside the circle, and leaves the same way.
          offset:
              Offset(math.sin(a), -math.cos(a)) *
              (reach + (1 - t) * widget.avatarSize * 0.4),
          child: Opacity(
            opacity: t.clamp(0, 1),
            child: Transform.scale(
              scale: math.max(0, 0.3 + 0.7 * t),
              child: child,
            ),
          ),
        ),
      ),
      child: Semantics(
        label: m.name,
        image: true,
        excludeSemantics: true,
        child: Container(
          width: widget.avatarSize,
          height: widget.avatarSize,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.ringColor ?? Theme.of(context).colorScheme.surface,
          ),
          child: ClipOval(child: m.avatar),
        ),
      ),
    );
  }
}
