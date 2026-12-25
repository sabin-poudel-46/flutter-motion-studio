import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Tone of a [ToastData].
enum ToastTone {
  /// Neutral information.
  info,

  /// Something worked.
  success,

  /// Something failed.
  error,
}

/// Content of one toast.
class ToastData {
  /// Creates a toast.
  const ToastData({
    required this.message,
    this.tone = ToastTone.info,
    this.actionLabel,
    this.onAction,
    this.duration = const Duration(seconds: 4),
  });

  /// Text.
  final String message;

  /// Icon and colour.
  final ToastTone tone;

  /// Optional button text.
  final String? actionLabel;

  /// Called when the button is pressed.
  final VoidCallback? onAction;

  /// Time on screen before leaving by itself.
  final Duration duration;
}

/// Hosts stacked toasts above [child].
///
/// Newer toasts push older ones back in depth instead of up the screen, so a
/// burst of messages never covers the content. Call
/// `ToastStack.of(context).show(...)` from anywhere below.
class ToastStack extends StatefulWidget {
  /// Creates a toast host.
  const ToastStack({
    super.key,
    required this.child,
    this.visibleToasts = 3,
    this.alignment = Alignment.bottomCenter,
    this.margin = const EdgeInsets.all(16),
    this.peek = 12,
    this.duration = const Duration(milliseconds: 460),
  });

  /// The application or screen.
  final Widget child;

  /// Toasts drawn at once.
  final int visibleToasts;

  /// Edge the stack grows from. Only the vertical component is used.
  final Alignment alignment;

  /// Distance from the screen edges.
  final EdgeInsets margin;

  /// How much of each older toast stays visible.
  final double peek;

  /// Time for the stack to rearrange.
  final Duration duration;

  /// The nearest toast host.
  static ToastStackState of(BuildContext context) =>
      context.findAncestorStateOfType<ToastStackState>()!;

  @override
  State<ToastStack> createState() => ToastStackState();
}

/// State of a [ToastStack]. Obtain it with [ToastStack.of].
class ToastStackState extends State<ToastStack> {
  /// Created by [ToastStack]. Reach it through a [GlobalKey].
  ToastStackState();

  final List<_Entry> _entries = [];
  int _nextId = 0;

  /// Shows [toast] at the front of the stack.
  void show(ToastData toast) {
    final entry = _Entry(_nextId++, toast);
    entry.timer = Timer(toast.duration, () => dismiss(entry.id));
    setState(() => _entries.add(entry));
  }

  /// Dismisses the toast with [id].
  void dismiss(int id) {
    final entry = _entries.where((e) => e.id == id).firstOrNull;
    if (entry == null || entry.leaving || !mounted) return;
    entry.timer?.cancel();
    setState(() => entry.leaving = true);
    entry.timer = Timer(Motion.duration(context, widget.duration), () {
      if (mounted) setState(() => _entries.remove(entry));
    });
  }

  @override
  void dispose() {
    for (final entry in _entries) {
      entry.timer?.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alive = _entries.where((e) => !e.leaving).toList();
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: SafeArea(
            child: Padding(
              padding: widget.margin,
              child: Stack(
                alignment: Alignment(0, widget.alignment.y),
                clipBehavior: Clip.none,
                children: [
                  for (final entry in _entries)
                    _buildToast(
                      entry,
                      entry.leaving
                          ? 0
                          : alive.length - 1 - alive.indexOf(entry),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildToast(_Entry entry, int depth) {
    final edge = widget.alignment.y >= 0 ? 1.0 : -1.0;
    final time = Motion.duration(context, widget.duration);
    final hidden = depth >= widget.visibleToasts;
    return TweenAnimationBuilder<double>(
      key: ValueKey(entry.id),
      tween: Tween(begin: 1, end: entry.leaving ? 1 : 0),
      duration: time,
      curve: entry.leaving ? Curves.easeIn : const SpringCurve(damping: 0.74),
      builder: (context, away, child) => Transform.translate(
        offset: Offset(0, 90 * away * edge),
        child: Opacity(opacity: (1 - away).clamp(0, 1), child: child),
      ),
      child: AnimatedSlide(
        duration: time,
        curve: MotionCurves.enter,
        offset: Offset(0, -edge * depth * widget.peek / 56),
        child: AnimatedScale(
          duration: time,
          curve: MotionCurves.enter,
          alignment: Alignment(0, -edge),
          scale: 1 - depth * 0.06,
          child: AnimatedOpacity(
            duration: time,
            opacity: hidden ? 0 : 1,
            child: Dismissible(
              key: ValueKey(entry.id),
              onDismissed: (_) {
                entry.timer?.cancel();
                setState(() => _entries.remove(entry));
              },
              child: _ToastCard(
                toast: entry.toast,
                dimmed: depth > 0,
                onAction: () {
                  entry.toast.onAction?.call();
                  dismiss(entry.id);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Entry {
  _Entry(this.id, this.toast);

  final int id;
  final ToastData toast;
  Timer? timer;
  bool leaving = false;
}

class _ToastCard extends StatelessWidget {
  const _ToastCard({
    required this.toast,
    required this.dimmed,
    required this.onAction,
  });

  final ToastData toast;
  final bool dimmed;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (toast.tone) {
      ToastTone.info => (Icons.info_rounded, const Color(0xFF6BA8FF)),
      ToastTone.success => (
        Icons.check_circle_rounded,
        const Color(0xFF4CCB8D),
      ),
      ToastTone.error => (Icons.error_rounded, const Color(0xFFFF7B72)),
    };
    // Dark in both themes: a toast has to stand apart from any page.
    const surface = Color(0xFF1D2130);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56, maxWidth: 440),
        padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: scheme.brightness == Brightness.dark
                ? const Color(0x33FFFFFF)
                : const Color(0x00FFFFFF),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        // Hosted above the app's own Material, so it brings its own.
        child: Material(
          type: MaterialType.transparency,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: dimmed ? 0 : 1,
            child: Row(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    toast.message,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (toast.actionLabel != null)
                  TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(foregroundColor: color),
                    child: Text(toast.actionLabel!),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
