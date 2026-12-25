import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Shows a dialog that springs out of the control that opened it.
///
/// Pass the trigger's [BuildContext] as [anchor] and the dialog grows from
/// there; leave it out to grow from the centre of the screen.
Future<T?> showSpringDialog<T>({
  /// Context below the target navigator.
  required BuildContext context,

  /// Builds the dialog content.
  required WidgetBuilder builder,

  /// Context of the trigger. The dialog grows from its centre.
  BuildContext? anchor,

  /// Whether tapping outside closes the dialog.
  bool barrierDismissible = true,

  /// Tint over the page.
  Color barrierColor = const Color(0x66101424),

  /// Blur over the page. Use 0 on low-end devices.
  double barrierBlur = 6,

  /// Length of the opening.
  Duration duration = const Duration(milliseconds: 560),

  /// Bounce of the opening. Lower is bouncier.
  double damping = 0.62,

  /// Whether to cover nested navigators as well.
  bool useRootNavigator = true,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final screen = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final box = anchor?.findRenderObject() as RenderBox?;
  final origin = box == null
      ? Offset.zero
      : box.localToGlobal(box.size.center(Offset.zero), ancestor: screen) -
            screen.size.center(Offset.zero);
  final reduced = Motion.reduced(context);
  return navigator.push<T>(
    RawDialogRoute<T>(
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: barrierColor,
      transitionDuration: reduced
          ? const Duration(milliseconds: 120)
          : duration,
      pageBuilder: (context, _, _) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(26),
                clipBehavior: Clip.antiAlias,
                child: Builder(builder: builder),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (context, animation, _, child) {
        if (reduced) return FadeTransition(opacity: animation, child: child);
        final closing = animation.status == AnimationStatus.reverse;
        final t = closing
            ? Curves.easeIn.transform(animation.value)
            : SpringCurve(damping: damping).transform(animation.value);
        final fade = (animation.value * (closing ? 1.6 : 4)).clamp(0.0, 1.0);
        final blur = barrierBlur * Curves.easeOut.transform(animation.value);
        return BackdropFilter(
          enabled: blur > 0.1,
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Opacity(
            opacity: fade,
            child: Transform.translate(
              offset: origin * (1 - t),
              child: Transform.scale(
                scale: closing ? 0.6 + 0.4 * t : 0.2 + 0.8 * t,
                child: child,
              ),
            ),
          ),
        );
      },
    ),
  );
}
