import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A piece of an onboarding illustration that moves at its own speed.
class OnboardingLayer {
  /// Creates a layer. Depth 0 moves with the page; higher values race ahead.
  const OnboardingLayer({
    required this.child,
    this.depth = 0,
    this.spin = 0,
    this.alignment = Alignment.center,
  });

  /// The artwork.
  final Widget child;

  /// Extra horizontal travel, as a fraction of the page width.
  final double depth;

  /// Rotation in radians applied across one page of travel.
  final double spin;

  /// Placement inside the illustration area.
  final Alignment alignment;
}

/// Content of a single onboarding page.
class OnboardingStep {
  /// Creates a page.
  const OnboardingStep({
    required this.title,
    required this.body,
    required this.color,
    required this.layers,
  });

  /// Headline.
  final String title;

  /// Supporting copy.
  final String body;

  /// Page background, blended with its neighbours while swiping.
  final Color color;

  /// Illustration, back to front.
  final List<OnboardingLayer> layers;
}

/// Onboarding carousel whose illustrations come apart in depth as you swipe.
class OnboardingPager extends StatefulWidget {
  /// Creates an onboarding carousel.
  const OnboardingPager({
    super.key,
    required this.steps,
    this.onFinished,
    this.foregroundColor = const Color(0xFF14171F),
    this.nextLabel = 'Next',
    this.finishLabel = 'Get started',
    this.pageDuration = const Duration(milliseconds: 700),
    this.padding = const EdgeInsets.all(24),
  });

  /// Pages in order.
  final List<OnboardingStep> steps;

  /// Called when the button is pressed on the last page.
  final VoidCallback? onFinished;

  /// Text, dots and button colour.
  final Color foregroundColor;

  /// Button label on all but the last page.
  final String nextLabel;

  /// Button label on the last page.
  final String finishLabel;

  /// Time to advance one page from the button.
  final Duration pageDuration;

  /// Padding around the text and controls.
  final EdgeInsets padding;

  @override
  State<OnboardingPager> createState() => _OnboardingPagerState();
}

class _OnboardingPagerState extends State<OnboardingPager> {
  final PageController _pages = PageController();

  double get _page => _pages.hasClients && _pages.position.hasContentDimensions
      ? _pages.page ?? 0
      : 0;

  void _next() {
    final index = _page.round();
    if (index == widget.steps.length - 1) {
      widget.onFinished?.call();
    } else if (Motion.reduced(context)) {
      _pages.jumpToPage(index + 1);
    } else {
      _pages.animateToPage(
        index + 1,
        duration: widget.pageDuration,
        curve: MotionCurves.move,
      );
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Color _background(double page) {
    final i = page.floor().clamp(0, widget.steps.length - 1);
    final next = (i + 1).clamp(0, widget.steps.length - 1);
    return Color.lerp(
      widget.steps[i].color,
      widget.steps[next].color,
      (page - i).clamp(0, 1),
    )!;
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.foregroundColor;
    final parallax = Motion.reduced(context) ? 0.0 : 1.0;
    return AnimatedBuilder(
      animation: _pages,
      builder: (context, pager) {
        final page = _page;
        final last = page > widget.steps.length - 1.5;
        return ColoredBox(
          color: _background(page),
          child: Column(
            children: [
              Expanded(child: pager!),
              Padding(
                padding: widget.padding.copyWith(top: 0),
                child: Row(
                  children: [
                    for (var i = 0; i < widget.steps.length; i++)
                      _dot(ink, (1 - (page - i).abs()).clamp(0, 1)),
                    const Spacer(),
                    TextButton(
                      onPressed: _next,
                      style: TextButton.styleFrom(
                        backgroundColor: ink,
                        foregroundColor: _background(page),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        minimumSize: const Size(0, 48),
                        shape: const StadiumBorder(),
                      ),
                      child: MotionSize(
                        duration: Motion.duration(
                          context,
                          const Duration(milliseconds: 300),
                        ),
                        curve: MotionCurves.enter,
                        child: Text(
                          last ? widget.finishLabel : widget.nextLabel,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
      child: PageView.builder(
        controller: _pages,
        itemCount: widget.steps.length,
        itemBuilder: (context, index) => AnimatedBuilder(
          animation: _pages,
          builder: (context, _) =>
              _buildStep(widget.steps[index], index - _page, parallax),
        ),
      ),
    );
  }

  Widget _dot(Color ink, double active) => Container(
    margin: const EdgeInsets.only(right: 7),
    width: 8 + 18 * active,
    height: 8,
    decoration: BoxDecoration(
      color: ink.withValues(alpha: 0.25 + 0.75 * active),
      borderRadius: BorderRadius.circular(4),
    ),
  );

  Widget _buildStep(OnboardingStep step, double delta, double parallax) {
    final visible = (1 - delta.abs() * 1.6).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, box) => Padding(
        padding: widget.padding.copyWith(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final layer in step.layers)
                    Align(
                      alignment: layer.alignment,
                      child: Transform.translate(
                        offset: Offset(
                          box.maxWidth * layer.depth * delta * parallax,
                          0,
                        ),
                        child: Transform.rotate(
                          angle: layer.spin * delta * parallax,
                          child: layer.child,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Opacity(
              opacity: visible,
              child: Transform.translate(
                offset: Offset(box.maxWidth * 0.18 * delta * parallax, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.title,
                      style: TextStyle(
                        fontSize: 28,
                        height: 1.1,
                        letterSpacing: -0.6,
                        fontWeight: FontWeight.w700,
                        color: widget.foregroundColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      step.body,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.4,
                        color: widget.foregroundColor.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
