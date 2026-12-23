import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';

import 'demo_kit.dart';
import 'entry.dart';

const _c = MotionCategory.advanced;

final List<MotionEntry> advancedEntries = [
  MotionEntry(
    id: 'flip-card',
    name: '3D flip card',
    component: 'FlipCard',
    file: 'flip_card',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'Tap to turn it, or drag it round and flick. A fast flick carries it through extra turns.',
    approach:
        'Rotation is an unbounded number of half-turns. On release the flick is projected forward and rounded to the nearest face, then a spring with the finger\'s velocity takes it there.',
    apis: [
      'Matrix4.rotateY',
      'SpringSimulation',
      'AnimationController.unbounded',
    ],
    performance:
        'Both faces stay mounted, so neither loses state. The hidden one is not painted.',
    accessibility:
        'The whole card is a button that flips it. Reduced motion shows the other face directly.',
    keywords: ['3d', 'credit card', 'turn', 'rotate'],
    hint: 'Tap it, or drag and flick',
    knobs: const [
      ChoiceKnob('axis', 'Axis', Axis.values, Axis.horizontal),
      RangeKnob(
        'perspective',
        'Perspective',
        1.2,
        min: 0.2,
        max: 3,
        decimals: 1,
      ),
      RangeKnob('lift', 'Lift', 0.08, min: 0, max: 0.3, decimals: 2),
    ],
    demo: (context, k) => FlipCard(
      axis: k.choice('axis'),
      perspective: k.number('perspective') / 1000,
      lift: k.number('lift'),
      front: const _BankCard(front: true),
      back: const _BankCard(front: false),
    ),
    code: (k) =>
        '''
FlipCard(
  axis: ${k.choice<Axis>('axis')},
  perspective: ${(k.number('perspective') / 1000).toStringAsFixed(4)},
  lift: ${k.numCode('lift', 2)},
  front: const Card(child: SizedBox(height: 190, child: Text('Front'))),
  back: const Card(child: Text('Back')),
)''',
    script: (s) async {
      await s.wait(300);
      await s.tap(FlipCard);
      await s.wait(1000);
      await s.path(const Offset(250, 200), [
        const Offset(-130, 0),
        const Offset(-60, 0),
      ], ms: 420);
      await s.wait(500);
      await s.drag(
        const Offset(90, 200),
        const Offset(160, 0),
        ms: 260,
        flick: true,
      );
      await s.wait(1100);
    },
  ),
  MotionEntry(
    id: 'tilt-parallax',
    name: 'Tilt parallax card',
    component: 'TiltParallaxCard',
    file: 'tilt_parallax_card',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.implicit,
    summary:
        'A card leans toward your finger while its layers drift apart and a highlight slides across it.',
    approach:
        'The pointer position becomes a lean vector on a spring. That vector tilts the card, shifts each layer by its depth, moves the shadow the opposite way and places the glare.',
    apis: ['Matrix4', 'SpringSimulation', 'MouseRegion', 'RadialGradient'],
    performance:
        'Transforms and one gradient. Wrap heavy layers in a RepaintBoundary.',
    accessibility:
        'Purely decorative; content stays readable at every angle. Reduced motion keeps the card flat.',
    keywords: ['parallax', '3d', 'hover', 'depth', 'glare'],
    hint: 'Drag across the card',
    knobs: const [
      RangeKnob('tilt', 'Tilt', 0.32, min: 0, max: 0.8, decimals: 2),
      RangeKnob('travel', 'Depth', 26, min: 0, max: 60, unit: ' px'),
      RangeKnob('glare', 'Glare', 0.35, min: 0, max: 0.8, decimals: 2),
    ],
    demo: (context, k) => SizedBox(
      width: 236,
      height: 310,
      child: TiltParallaxCard(
        maxTilt: k.number('tilt'),
        travel: k.number('travel'),
        glare: k.number('glare'),
        layers: const [
          ParallaxLayer(child: Scenery(2)),
          ParallaxLayer(
            depth: 0.7,
            child: Align(
              alignment: Alignment(0.3, -0.25),
              child: Icon(
                Icons.sailing_rounded,
                size: 104,
                color: Colors.white,
              ),
            ),
          ),
          ParallaxLayer(
            depth: 0.8,
            child: Align(
              alignment: Alignment(-0.55, 0.8),
              child: Text(
                'Night\ncrossing',
                style: TextStyle(
                  fontSize: 35,
                  height: 1,
                  letterSpacing: -1.2,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
    code: (k) =>
        '''
SizedBox(
  width: 236,
  height: 310,
  child: TiltParallaxCard(
    maxTilt: ${k.numCode('tilt', 2)},
    travel: ${k.numCode('travel')},
    glare: ${k.numCode('glare', 2)},
    layers: const [
      ParallaxLayer(child: ColoredBox(color: Colors.indigo)),
      ParallaxLayer(depth: 1, child: Center(child: Text('Night crossing'))),
    ],
  ),
)''',
    script: (s) async {
      await s.wait(200);
      await s.path(const Offset(100, 90), const [
        Offset(150, 30),
        Offset(130, 200),
        Offset(-10, 210),
        Offset(0, 20),
      ], ms: 640);
      await s.wait(900);
    },
  ),
  MotionEntry(
    id: 'particle-background',
    name: 'Particle field',
    component: 'ParticleField',
    file: 'particle_field',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'Points drift, link up with their neighbours and scatter from your finger.',
    approach:
        'A Ticker advances a small simulation with a clamped time step. The painter listens to the simulation, so no widget rebuilds. The starting layout is seeded and identical on every run.',
    apis: ['Ticker', 'CustomPainter', 'ChangeNotifier', 'Listener'],
    performance:
        'Links are checked pairwise, about a thousand comparisons at the default count. Keep it under 120 particles on phones.',
    accessibility:
        'Decorative. Reduced motion stops the ticker and leaves a still constellation.',
    loops: true,
    fullBleed: true,
    keywords: ['constellation', 'network', 'background', 'physics'],
    hint: 'Touch the field',
    knobs: const [
      RangeKnob('count', 'Particles', 46, min: 10, max: 110),
      RangeKnob('speed', 'Speed', 16, min: 0, max: 80),
      RangeKnob('link', 'Link distance', 78, min: 20, max: 130, unit: ' px'),
    ],
    demo: (context, k) => ParticleField(
      count: k.number('count').round(),
      speed: k.number('speed'),
      linkDistance: k.number('link'),
      color: const Color(0xFFFFC46B),
      child: const Align(
        alignment: Alignment(-0.75, 0.82),
        child: IgnorePointer(
          child: Text(
            'Find your\nconstellation',
            style: TextStyle(
              fontSize: 34,
              height: 1.05,
              letterSpacing: -1.2,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ),
    ),
    code: (k) =>
        '''
ParticleField(
  count: ${k.numCode('count')},
  speed: ${k.numCode('speed')},
  linkDistance: ${k.numCode('link')},
  child: const Center(child: Text('Welcome')),
)''',
    script: (s) async {
      await s.wait(1000);
      await s.path(const Offset(90, 110), const [
        Offset(160, 60),
        Offset(60, 150),
      ], ms: 900);
      await s.wait(1500);
    },
  ),
  MotionEntry(
    id: 'confetti-burst',
    name: 'Confetti burst',
    component: 'ConfettiBurst',
    file: 'confetti_burst',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'Paper confetti that launches, slows in the air, flutters and falls at its own terminal speed.',
    approach:
        'Each piece has a closed-form position under gravity and drag, so a frame depends only on elapsed time. Nothing is integrated or allocated per frame. Darkening the reverse side is what sells the paper.',
    apis: ['CustomPainter', 'AnimationController', 'ChangeNotifier'],
    performance:
        'About ninety transformed rectangles for under three seconds. Repaints are isolated from the content underneath.',
    accessibility:
        'Never carries information, so reduced motion skips it completely.',
    keywords: ['celebration', 'party', 'particles', 'success'],
    hint: 'Celebrate',
    fullBleed: true,
    knobs: const [
      RangeKnob('count', 'Pieces', 90, min: 20, max: 240),
      RangeKnob('power', 'Power', 760, min: 300, max: 1300),
      RangeKnob('spread', 'Spread', 1.3, min: 0.3, max: 6.2, decimals: 1),
    ],
    state: 'final _confetti = ConfettiController();',
    demo: (context, k) => Keep(
      create: (_) => ConfettiController(),
      dispose: (c) => c.dispose(),
      builder: (context, confetti) => ConfettiBurst(
        controller: confetti,
        count: k.number('count').round(),
        power: k.number('power'),
        spread: k.number('spread'),
        origin: const Alignment(0, 0.45),
        child: Align(
          alignment: const Alignment(0, 0.55),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(160, 54)),
            onPressed: confetti.fire,
            child: const Text('Celebrate'),
          ),
        ),
      ),
    ),
    code: (k) =>
        '''
ConfettiBurst(
  controller: _confetti,
  count: ${k.numCode('count')},
  power: ${k.numCode('power')},
  spread: ${k.numCode('spread', 1)},
  child: Center(
    child: FilledButton(
      onPressed: _confetti.fire,
      child: const Text('Celebrate'),
    ),
  ),
)''',
    script: (s) async {
      await s.wait(300);
      await s.tap('Celebrate');
      await s.wait(3200);
    },
  ),
  MotionEntry(
    id: 'shape-morph',
    name: 'Shape morph',
    component: 'ShapeMorph',
    file: 'shape_morph',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.implicit,
    summary:
        'Circle, star, flower, triangle and more melt into one another on a loose spring.',
    approach:
        'Every shape is a function from angle to radius, sampled at the same 180 angles. Two shapes then blend by interpolating radii, and an interrupted morph continues from whatever is on screen.',
    apis: [
      'TweenAnimationBuilder',
      'Tween.lerp',
      'Path.addPolygon',
      'CustomClipper',
    ],
    performance:
        'A 180-point polygon per frame. Clipping a child doubles the path work, so leave child out if you do not need it.',
    accessibility:
        'Decorative unless you give it a child. Reduced motion switches outlines instantly.',
    curve: SpringCurve(damping: 0.5),
    curveName: 'SpringCurve(damping: 0.5)',
    keywords: ['blob', 'path', 'material 3 expressive', 'polygon'],
    hint: 'Tap the shape',
    knobs: const [
      ChoiceKnob('shape', 'Start shape', MorphShape.values, MorphShape.circle),
      RangeKnob.ms('duration', 'Duration', 900, min: 300, max: 2500),
      SwitchKnob('spin', 'Spin', initial: true),
    ],
    state: 'MorphShape _shape = MorphShape.circle;',
    demo: (context, k) => Hold(0, (context, i, set) {
      final n = MorphShape.values.length;
      return Semantics(
        button: true,
        label: 'Next shape',
        child: GestureDetector(
          onTap: () => set(i + 1),
          child: ShapeMorph(
            shape: MorphShape
                .values[(k.choice<MorphShape>('shape').index + i) % n],
            size: 270,
            turns: k.flag('spin') ? i * 0.25 : 0,
            duration: k.ms('duration'),
            colors: [
              const [Color(0xFFFFC46B), Color(0xFFF0442E)],
              const [Color(0xFF8FE0C8), Color(0xFF0C7A69)],
              const [Color(0xFFB7A9FF), Color(0xFF5B4FE0)],
              const [Color(0xFFFFA9C4), Color(0xFFC32A5E)],
            ][i % 4],
          ),
        ),
      );
    }),
    code: (k) =>
        '''
GestureDetector(
  onTap: () => setState(() => _shape = MorphShape.star),
  child: ShapeMorph(
    shape: _shape,
    size: 270,
    duration: ${k.msCode('duration')},
    colors: const [Color(0xFFFFC46B), Color(0xFFF0442E)],
  ),
)''',
    script: (s) async {
      await s.wait(300);
      for (var i = 0; i < 5; i++) {
        await s.tap(ShapeMorph);
        await s.wait(680);
      }
      await s.wait(300);
    },
  ),
  MotionEntry(
    id: 'magnetic-button',
    name: 'Magnetic button',
    component: 'MagneticButton',
    file: 'magnetic_button',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.implicit,
    summary:
        'The button is drawn to a nearby finger and wobbles home when you leave.',
    approach:
        'A region around the button tracks the pointer. The surface follows a fraction of the distance and the label a little more. Swapping to a looser spring on release is what makes it wobble.',
    apis: [
      'MouseRegion',
      'Listener',
      'SpringSimulation',
      'Transform.translate',
    ],
    performance: 'Two translations. Nothing runs until the pointer is near.',
    accessibility:
        'A normal button to assistive technology. Reduced motion removes the pull and keeps the press.',
    keywords: ['hover', 'attract', 'cursor', 'pointer'],
    hint: 'Move around the button',
    knobs: const [
      RangeKnob('strength', 'Strength', 0.42, min: 0, max: 1, decimals: 2),
      RangeKnob('label', 'Label pull', 0.24, min: 0, max: 0.6, decimals: 2),
      RangeKnob('reach', 'Reach', 60, min: 10, max: 90, unit: ' px'),
    ],
    demo: (context, k) => MagneticButton(
      onPressed: () {},
      semanticLabel: 'Start',
      strength: k.number('strength'),
      labelStrength: k.number('label'),
      reach: k.number('reach'),
      child: Text(
        'Pull me',
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onPrimary,
        ),
      ),
    ),
    code: (k) =>
        '''
MagneticButton(
  onPressed: () {},
  strength: ${k.numCode('strength', 2)},
  labelStrength: ${k.numCode('label', 2)},
  reach: ${k.numCode('reach')},
  child: const Text('Pull me'),
)''',
    script: (s) async {
      await s.wait(200);
      await s.path(const Offset(110, 170), const [
        Offset(150, -10),
        Offset(140, 70),
        Offset(10, 70),
        Offset(150, 20),
      ], ms: 560);
      await s.wait(1100);
    },
  ),
  MotionEntry(
    id: 'text-reveal',
    name: 'Text reveal',
    component: 'TextReveal',
    file: 'text_reveal',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.explicit,
    summary:
        'A headline assembles letter by letter: climbing from the baseline, coming into focus, or swinging down on hinges.',
    approach:
        'Words are rows of single letters inside a Wrap, so lines break between words only. One controller feeds every letter a delayed, eased progress, and finished letters drop their effect layers.',
    apis: ['AnimationController', 'Wrap', 'ImageFiltered', 'Matrix4.rotateX'],
    performance:
        'Focus blurs each moving letter, so keep it to headlines. Rise and hinge are cheap. Kerning between letters is lost; do not use it for body text.',
    accessibility:
        'Screen readers get the complete sentence immediately. Reduced motion shows it at once.',
    curve: MotionCurves.enter,
    curveName: 'MotionCurves.enter',
    replayOnTune: true,
    keywords: ['typography', 'headline', 'letters', 'split text'],
    knobs: const [
      ChoiceKnob(
        'reveal',
        'Style',
        TextRevealStyle.values,
        TextRevealStyle.rise,
      ),
      RangeKnob.ms('letter', 'Letter', 620, min: 200, max: 1600),
      RangeKnob.ms('stagger', 'Stagger', 26, min: 0, max: 120),
    ],
    demo: (context, k) => Hold(
      0,
      (context, i, set) => Align(
        alignment: Alignment.centerLeft,
        child: TextReveal(
          'Good motion\nknows when\nto stop.',
          reveal: k.choice('reveal'),
          letterDuration: k.ms('letter'),
          stagger: k.ms('stagger'),
          style: const TextStyle(
            fontSize: 48,
            height: 1.08,
            letterSpacing: -1.6,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    ),
    code: (k) =>
        '''
TextReveal(
  'Good motion\\nknows when\\nto stop.',
  reveal: ${k.choice<TextRevealStyle>('reveal')},
  letterDuration: ${k.msCode('letter')},
  stagger: ${k.msCode('stagger')},
  style: Theme.of(context).textTheme.displaySmall,
)''',
    script: (s) => s.wait(2600),
  ),
  MotionEntry(
    id: 'liquid-swipe',
    name: 'Liquid swipe',
    component: 'LiquidSwipe',
    file: 'liquid_swipe',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'Pull the next page in from the edge as a swelling wave that follows your finger up and down.',
    approach:
        'The next page is clipped to a path with a flat edge and a bulge. The bulge grows first and the edge follows in the second half, so the wave leads and the page floods in behind it.',
    apis: [
      'CustomClipper',
      'Path.cubicTo',
      'SpringSimulation',
      'AnimationController',
    ],
    performance:
        'Two full-size layers and one clip while swiping. Pages are repaint boundaries.',
    accessibility:
        'The arrow is a labelled button that does the same as the swipe. Reduced motion changes page instantly.',
    keywords: ['wave', 'onboarding', 'pager', 'clip'],
    hint: 'Pull from the right edge',
    fullBleed: true,
    knobs: const [
      RangeKnob('commit', 'Commit at', 0.32, min: 0.1, max: 0.7, decimals: 2),
      RangeKnob('peek', 'Edge peek', 18, min: 0, max: 40, unit: ' px'),
    ],
    demo: (context, k) => LiquidSwipe(
      commitDistance: k.number('commit'),
      edgePeek: k.number('peek'),
      pages: [
        for (final (text, color) in const [
          ('Slow\nmornings', Color(0xFFE0533A)),
          ('Long\nlunches', Color(0xFF1F6F8B)),
          ('Late\nswims', Color(0xFF5A3E9E)),
        ])
          ColoredBox(
            color: color,
            child: Align(
              alignment: const Alignment(-0.75, -0.55),
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 46,
                  height: 1,
                  letterSpacing: -1.8,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    ),
    code: (k) =>
        '''
LiquidSwipe(
  commitDistance: ${k.numCode('commit', 2)},
  edgePeek: ${k.numCode('peek')},
  onPageChanged: (index) {},
  pages: const [
    ColoredBox(color: Color(0xFFE0533A), child: Center(child: Text('One'))),
    ColoredBox(color: Color(0xFF1F6F8B), child: Center(child: Text('Two'))),
  ],
)''',
    script: (s) async {
      await s.wait(500);
      await s.drag(const Offset(335, 250), const Offset(-90, -30), ms: 600);
      await s.wait(700);
      await s.drag(const Offset(335, 250), const Offset(-200, 20), ms: 800);
      await s.wait(1400);
    },
  ),
  MotionEntry(
    id: 'glass-panel',
    name: 'Glass panel',
    component: 'GlassPanel',
    file: 'glass_panel',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.implicit,
    summary:
        'Frosted glass with a rim light that chases your finger. Press and the frost clears.',
    approach:
        'A BackdropFilter blurs what is behind. The light position is a spring target that feeds both the inner glow and the gradient stroke round the rim, so the two always agree.',
    apis: [
      'BackdropFilter',
      'ImageFilter.blur',
      'RadialGradient',
      'SpringSimulation',
    ],
    performance:
        'Backdrop blur re-samples everything beneath it. Use one or two panels per screen and avoid them in scrolling lists.',
    accessibility:
        'Raise the tint if text sits on busy backgrounds. Reduced motion keeps the light but not the swell.',
    keywords: ['glassmorphism', 'blur', 'frost', 'translucent'],
    hint: 'Press and drag on the glass',
    fullBleed: true,
    knobs: const [
      RangeKnob('blur', 'Blur', 18, min: 0, max: 40),
      RangeKnob('radius', 'Corner radius', 30, min: 4, max: 60, unit: ' px'),
      RangeKnob('rim', 'Rim', 1.4, min: 0, max: 5, decimals: 1, unit: ' px'),
    ],
    demo: (context, k) => AuroraBackground(
      period: const Duration(seconds: 24),
      child: Center(
        child: SizedBox(
          width: 290,
          child: GlassPanel(
            blur: k.number('blur'),
            radius: k.number('radius'),
            rimWidth: k.number('rim'),
            padding: const EdgeInsets.all(24),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white, fontSize: 16),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Reykjavik'),
                  Text(
                    '−4°',
                    style: TextStyle(
                      fontSize: 84,
                      height: 1.1,
                      letterSpacing: -4,
                      fontWeight: FontWeight.w300,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text('Clear until midnight, then snow from the west.'),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    code: (k) =>
        '''
GlassPanel(
  blur: ${k.numCode('blur')},
  radius: ${k.numCode('radius')},
  rimWidth: ${k.numCode('rim', 1)},
  child: const Text('Clear until midnight'),
)''',
    script: (s) async {
      await s.wait(500);
      await s.path(const Offset(90, 140), const [
        Offset(170, 10),
        Offset(170, 120),
        Offset(20, 130),
      ], ms: 800);
      await s.wait(1000);
    },
  ),
  MotionEntry(
    id: 'dot-field',
    name: 'Dot field',
    component: 'DotField',
    file: 'dot_field',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'A sheet of dots on springs. Press to dent it, tap to send a ripple through.',
    approach:
        'Displacements live in flat Float32Lists and are integrated per tick. Each dot is a damped spring to its home; touches push nearby dots and taps add an expanding ring of impulses. The ticker sleeps when the sheet is flat.',
    apis: ['Ticker', 'Float32List', 'CustomPainter', 'Listener'],
    performance:
        'About four hundred dots at the default spacing, without per-frame allocations. Halving the spacing quadruples the work.',
    accessibility: 'Decorative. Reduced motion keeps the sheet flat.',
    fullBleed: true,
    keywords: ['grid', 'ripple', 'mesh', 'physics', 'interactive'],
    hint: 'Tap and drag anywhere',
    knobs: const [
      RangeKnob('spacing', 'Spacing', 18, min: 12, max: 36, unit: ' px'),
      RangeKnob('force', 'Force', 30, min: 5, max: 70),
      RangeKnob('damping', 'Damping', 9, min: 3, max: 26),
    ],
    demo: (context, k) => DotField(
      spacing: k.number('spacing'),
      force: k.number('force'),
      damping: k.number('damping'),
      color: const Color(0xFF5E6890),
      activeColor: const Color(0xFFFFB02E),
    ),
    code: (k) =>
        '''
DotField(
  spacing: ${k.numCode('spacing')},
  force: ${k.numCode('force')},
  damping: ${k.numCode('damping')},
  child: const Center(child: Text('Touch me')),
)''',
    script: (s) async {
      await s.wait(200);
      await s.tap(const Offset(180, 200));
      await s.wait(1000);
      await s.path(const Offset(70, 110), const [
        Offset(210, 30),
        Offset(190, 190),
        Offset(30, 200),
      ], ms: 700);
      await s.wait(1300);
    },
  ),
  MotionEntry(
    id: 'stacked-scroll-cards',
    name: 'Stacked scroll cards',
    component: 'StackedScrollCards',
    file: 'stacked_scroll_cards',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'Cards pin at the top and sink into a pile as the next one slides over them.',
    approach:
        'All cards share a Stack inside a scroll view. Each card compares its natural position with the scroll offset to get a continuous depth, and depth decides its position, scale and shade.',
    apis: ['ScrollController', 'AnimatedBuilder', 'Stack', 'Transform.scale'],
    performance:
        'Only cards near the viewport and the top few of the pile are built. Each is a repaint boundary.',
    accessibility:
        'Reduced motion replaces the pile with an ordinary list in the same order.',
    fullBleed: true,
    keywords: ['scroll', 'sticky', 'wallet', 'pile'],
    hint: 'Scroll the cards',
    knobs: const [
      RangeKnob('peek', 'Peek', 16, min: 0, max: 34, unit: ' px'),
      RangeKnob('scale', 'Scale step', 0.055, min: 0, max: 0.14, decimals: 3),
      RangeKnob('stacked', 'Pile size', 3, min: 1, max: 5),
    ],
    demo: (context, k) => StackedScrollCards(
      itemCount: 6,
      itemExtent: 200,
      peek: k.number('peek'),
      scaleStep: k.number('scale'),
      maxStacked: k.number('stacked').round(),
      itemBuilder: (context, i) => Scenery(
        i,
        child: Align(
          alignment: const Alignment(-0.85, 0.78),
          child: Text(
            const [
              'Dusk',
              'Fjord',
              'Violet hour',
              'Blossom',
              'Valley',
              'Ember',
            ][i],
            style: const TextStyle(
              fontSize: 32,
              letterSpacing: -1,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ),
    ),
    code: (k) =>
        '''
StackedScrollCards(
  itemCount: 6,
  itemExtent: 200,
  peek: ${k.numCode('peek')},
  scaleStep: ${k.numCode('scale', 3)},
  maxStacked: ${k.numCode('stacked')},
  itemBuilder: (context, index) => ColoredBox(
    color: Colors.primaries[index],
    child: Center(child: Text('Card \$index')),
  ),
)''',
    script: (s) async {
      await s.wait(300);
      await s.drag(const Offset(180, 340), const Offset(0, -290), ms: 1300);
      await s.wait(200);
      await s.drag(const Offset(180, 340), const Offset(0, -290), ms: 1300);
      await s.wait(700);
    },
  ),
  MotionEntry(
    id: 'staggered-list',
    name: 'Reveal on scroll',
    component: 'RevealOnScroll',
    file: 'reveal_on_scroll',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.explicit,
    summary:
        'List rows tip up into place as they enter the screen. The first screenful arrives as a wave.',
    approach:
        'Each row listens to its scroll position until it has been revealed, then unsubscribes. Rows visible on the first frame are staggered by index; rows found by scrolling start immediately, because the scroll already spaces them out.',
    apis: [
      'Scrollable.of',
      'ScrollPosition',
      'AnimationController',
      'Matrix4.rotateX',
    ],
    performance:
        'Works with lazy lists. A finished row has no listener and no running ticker.',
    accessibility:
        'Rows are in the semantics tree from the start. Reduced motion shows them in place.',
    curve: MotionCurves.enter,
    curveName: 'MotionCurves.enter',
    replayOnTune: true,
    fullBleed: true,
    keywords: ['stagger', 'list', 'scroll', 'entrance', 'viewport'],
    hint: 'Scroll down',
    knobs: const [
      RangeKnob.ms('duration', 'Duration', 720, min: 200, max: 2000),
      RangeKnob.ms('stagger', 'Stagger', 60, min: 0, max: 240),
      RangeKnob('tilt', 'Tilt', 0.35, min: 0, max: 1, decimals: 2),
    ],
    demo: (context, k) => ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 14,
      itemBuilder: (context, i) => RevealOnScroll(
        index: i,
        duration: k.ms('duration'),
        stagger: k.ms('stagger'),
        beginTilt: k.number('tilt'),
        child: Container(
          height: 84,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF2A3154),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(dimension: 60, child: Scenery(i)),
              ),
              const SizedBox(width: 14),
              Text(
                const ['Ember', 'Tidal', 'Lowlight', 'Petal', 'Fern'][i % 5],
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    code: (k) =>
        '''
ListView.builder(
  itemBuilder: (context, index) => RevealOnScroll(
    index: index,
    duration: ${k.msCode('duration')},
    stagger: ${k.msCode('stagger')},
    beginTilt: ${k.numCode('tilt', 2)},
    child: ListTile(title: Text('Row \$index')),
  ),
)''',
    script: (s) async {
      await s.wait(1500);
      await s.drag(const Offset(180, 330), const Offset(0, -280), ms: 700);
      await s.wait(500);
      await s.drag(const Offset(180, 330), const Offset(0, -280), ms: 700);
      await s.wait(900);
    },
  ),
  MotionEntry(
    id: 'spring-trail',
    name: 'Spring trail',
    component: 'SpringTrail',
    file: 'spring_trail',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'Drag a chain of bubbles that spring after one another, then throw it to dock on either side.',
    approach:
        'Each bubble is a damped spring to the one ahead, integrated by a Ticker in two half-steps for stability. On release the throw is projected to choose a side, and everyone regroups behind the leader.',
    apis: ['Ticker', 'GestureDetector', 'ValueNotifier', 'Offset'],
    performance:
        'The ticker stops when the chain comes to rest. Only the bubbles rebuild, not the content below.',
    accessibility:
        'The leader takes a tap callback; give it a labelled child. Reduced motion moves the group directly.',
    keywords: ['chat heads', 'physics', 'chain', 'drag', 'follow'],
    hint: 'Drag the bubbles and throw them',
    fullBleed: true,
    knobs: const [
      RangeKnob('stiffness', 'Stiffness', 320, min: 80, max: 800),
      RangeKnob('damping', 'Damping', 21, min: 6, max: 40),
      RangeKnob('size', 'Size', 72, min: 44, max: 92, unit: ' px'),
    ],
    demo: (context, k) => SpringTrail(
      key: ValueKey(k.number('size')),
      stiffness: k.number('stiffness'),
      damping: k.number('damping'),
      bubbleSize: k.number('size'),
      bubbles: const [Portrait(1), Portrait(3), Portrait(0), Portrait(4)],
    ),
    code: (k) =>
        '''
SpringTrail(
  stiffness: ${k.numCode('stiffness')},
  damping: ${k.numCode('damping')},
  bubbleSize: ${k.numCode('size')},
  bubbles: const [
    ColoredBox(color: Colors.teal),
    ColoredBox(color: Colors.orange),
    ColoredBox(color: Colors.pink),
  ],
  child: const Scaffold(),
)''',
    script: (s) async {
      await s.wait(300);
      await s.path(const Offset(310, 160), const [
        Offset(-180, -60),
        Offset(-220, 130),
        Offset(-60, 170),
        Offset(-90, 20),
      ], ms: 600);
      await s.wait(200);
      await s.drag(
        const Offset(50, 180),
        const Offset(200, 90),
        ms: 360,
        flick: true,
      );
      await s.wait(1300);
    },
  ),
];

class _BankCard extends StatelessWidget {
  const _BankCard({required this.front});
  final bool front;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: SizedBox(
      height: 192,
      width: double.infinity,
      child: front
          ? const Scenery(
              0,
              child: Padding(
                padding: EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tidewater',
                      style: TextStyle(
                        fontSize: 21,
                        letterSpacing: -0.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Spacer(),
                    Text(
                      '••••  ••••  ••••  4207',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ColoredBox(
              color: const Color(0xFF4E2340),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 26),
                  Container(height: 42, color: const Color(0xFF1C0C17)),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFE2AE),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Transform.rotate(
                          angle: -math.pi / 40,
                          child: const Text(
                            '318',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    ),
  );
}
