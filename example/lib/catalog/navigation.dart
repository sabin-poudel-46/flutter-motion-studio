import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';

import 'demo_kit.dart';
import 'entry.dart';

const _c = MotionCategory.navigation;

final List<MotionEntry> navigationEntries = [
  MotionEntry(
    id: 'bottom-navigation-morph',
    name: 'Morphing bottom bar',
    component: 'MorphingBottomBar',
    file: 'morphing_bottom_bar',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.implicit,
    summary:
        'The selection pill stretches toward the tab you tapped, then its tail catches up.',
    approach:
        'The left and right edges of the pill are separate springs. Whichever edge leads the move gets the stiffer one, and that difference in timing is the stretch. Slots resize on a third spring to make room for the label.',
    apis: [
      'SpringSimulation',
      'Positioned',
      'TweenAnimationBuilder',
      'LayoutBuilder',
    ],
    performance:
        'A handful of positioned boxes, with no clipping layers beyond the labels. Nothing ticks at rest.',
    accessibility:
        'Every destination is a labelled button with a selected state, including those showing only an icon.',
    keywords: ['tab bar', 'pill', 'indicator', 'bottom nav'],
    hint: 'Tap through the tabs',
    fullBleed: true,
    knobs: const [
      ColorKnob('pill', 'Pill', Color(0xFF0C7A69)),
      RangeKnob('radius', 'Corner radius', 26, min: 8, max: 34, unit: ' px'),
      RangeKnob('flex', 'Selected width', 2.1, min: 1.2, max: 3, decimals: 1),
    ],
    state: 'int _index = 0;',
    demo: (context, k) => Hold(
      0,
      (context, index, set) => Column(
        children: [
          Expanded(child: _Pages(index: index)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: MorphingBottomBar(
              currentIndex: index,
              onChanged: set,
              pillColor: k.color('pill'),
              selectedColor: Colors.white,
              radius: k.number('radius'),
              selectedFlex: k.number('flex'),
              height: 68,
              backgroundColor: Theme.of(context).colorScheme.surface,
              items: const [
                MorphingBarItem(icon: Icons.home_rounded, label: 'Home'),
                MorphingBarItem(icon: Icons.search_rounded, label: 'Search'),
                MorphingBarItem(icon: Icons.favorite_rounded, label: 'Saved'),
                MorphingBarItem(icon: Icons.person_rounded, label: 'You'),
              ],
            ),
          ),
        ],
      ),
    ),
    code: (k) =>
        '''
MorphingBottomBar(
  currentIndex: _index,
  onChanged: (index) => setState(() => _index = index),
  pillColor: ${k.colorCode('pill')},
  radius: ${k.numCode('radius')},
  selectedFlex: ${k.numCode('flex', 1)},
  items: const [
    MorphingBarItem(icon: Icons.home_rounded, label: 'Home'),
    MorphingBarItem(icon: Icons.search_rounded, label: 'Search'),
    MorphingBarItem(icon: Icons.person_rounded, label: 'You'),
  ],
)''',
    script: (s) async {
      await s.wait(400);
      await s.tap(Icons.favorite_rounded);
      await s.wait(750);
      await s.tap(Icons.person_rounded);
      await s.wait(750);
      await s.tap(Icons.home_rounded);
      await s.wait(1000);
    },
  ),
  MotionEntry(
    id: 'liquid-tab-transition',
    name: 'Liquid navigation bar',
    component: 'LiquidNavBar',
    file: 'liquid_nav_bar',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'The bubble sinks through the bar, the dip slides across, and it surfaces holding the new icon.',
    approach:
        'One controller runs two functions: horizontal travel of the dip and vertical dive of the bubble. The dip becomes shallower while the bubble is under, so the surface looks as if it closes and reopens.',
    apis: ['CustomPainter', 'Path.cubicTo', 'AnimationController'],
    performance:
        'One path and one circle per frame. A tap during travel starts the next move from the current position.',
    accessibility:
        'Destinations are labelled buttons with selected states. Reduced motion moves the bubble instantly.',
    keywords: ['curved', 'tab bar', 'bubble', 'notch'],
    hint: 'Tap an icon',
    fullBleed: true,
    knobs: const [
      RangeKnob.ms('duration', 'Duration', 720, min: 300, max: 1800),
      RangeKnob('bubble', 'Bubble', 54, min: 44, max: 64, unit: ' px'),
      ColorKnob('color', 'Bubble colour', Color(0xFF0C7A69)),
    ],
    state: 'int _index = 0;',
    demo: (context, k) => Hold(
      0,
      (context, index, set) => Column(
        children: [
          Expanded(child: _Pages(index: index)),
          LiquidNavBar(
            icons: const [
              Icons.home_rounded,
              Icons.search_rounded,
              Icons.favorite_rounded,
              Icons.person_rounded,
            ],
            labels: const ['Home', 'Search', 'Saved', 'You'],
            currentIndex: index,
            onChanged: set,
            duration: k.ms('duration'),
            bubbleSize: k.number('bubble'),
            bubbleColor: k.color('color'),
            selectedIconColor: Colors.white,
          ),
        ],
      ),
    ),
    code: (k) =>
        '''
LiquidNavBar(
  icons: const [Icons.home_rounded, Icons.search_rounded, Icons.person_rounded],
  labels: const ['Home', 'Search', 'You'],
  currentIndex: _index,
  onChanged: (index) => setState(() => _index = index),
  duration: ${k.msCode('duration')},
  bubbleSize: ${k.numCode('bubble')},
  bubbleColor: ${k.colorCode('color')},
)''',
    script: (s) async {
      await s.wait(400);
      await s.tap(const Offset(225, 368));
      await s.wait(1000);
      await s.tap(const Offset(315, 368));
      await s.wait(1000);
      await s.tap(const Offset(45, 368));
      await s.wait(1100);
    },
  ),
  MotionEntry(
    id: 'floating-dock',
    name: 'Floating dock',
    component: 'FloatingDock',
    file: 'floating_dock',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.implicit,
    summary:
        'Icons swell under your finger as you slide along the dock. Release to choose.',
    approach:
        'Tile scale is a Gaussian of its distance from the finger, so the bulge moves continuously instead of stepping from tile to tile. A spring fades the whole effect in and out.',
    apis: [
      'GestureDetector',
      'MouseRegion',
      'SpringSimulation',
      'Transform.scale',
    ],
    performance:
        'Rebuilds a short row on pointer moves. Tiles scale by transform; only their widths affect layout.',
    accessibility:
        'Each tile is a labelled button that works with a single activation. Reduced motion disables the swell and keeps the label bubble.',
    keywords: ['macos', 'magnify', 'floating', 'hover'],
    hint: 'Slide across the dock',
    fullBleed: true,
    knobs: const [
      RangeKnob(
        'magnification',
        'Magnification',
        0.65,
        min: 0,
        max: 1.2,
        decimals: 2,
      ),
      RangeKnob('reach', 'Reach', 1.35, min: 0.6, max: 2.5, decimals: 2),
    ],
    state: 'int _index = 0;',
    demo: (context, k) => Hold(
      1,
      (context, index, set) => Column(
        children: [
          Expanded(child: _Pages(index: index)),
          Padding(
            padding: const EdgeInsets.only(bottom: 26),
            child: FloatingDock(
              key: const ValueKey('dock'),
              selectedIndex: index,
              onSelected: set,
              magnification: k.number('magnification'),
              reach: k.number('reach'),
              items: const [
                DockItem(
                  icon: Icons.inbox_rounded,
                  label: 'Inbox',
                  color: Color(0xFF2C5FD6),
                ),
                DockItem(
                  icon: Icons.photo_rounded,
                  label: 'Photos',
                  color: Color(0xFFD9481F),
                ),
                DockItem(
                  icon: Icons.headphones_rounded,
                  label: 'Music',
                  color: Color(0xFFC32A5E),
                ),
                DockItem(
                  icon: Icons.map_rounded,
                  label: 'Maps',
                  color: Color(0xFF0C7A69),
                ),
                DockItem(
                  icon: Icons.note_alt_rounded,
                  label: 'Notes',
                  color: Color(0xFF9A6100),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    code: (k) =>
        '''
FloatingDock(
  selectedIndex: _index,
  onSelected: (index) => setState(() => _index = index),
  magnification: ${k.numCode('magnification', 2)},
  reach: ${k.numCode('reach', 2)},
  items: const [
    DockItem(icon: Icons.inbox_rounded, label: 'Inbox', color: Color(0xFF2C5FD6)),
    DockItem(icon: Icons.photo_rounded, label: 'Photos', color: Color(0xFFD9481F)),
  ],
)''',
    script: (s) async {
      await s.wait(400);
      await s.path(
        'dock',
        [const Offset(214, 0), const Offset(50, 0), const Offset(168, 0)],
        at: const Alignment(-0.8, 0),
        ms: 1000,
        settle: 200,
      );
      await s.wait(700);
    },
  ),
  MotionEntry(
    id: 'radial-menu',
    name: 'Radial menu',
    component: 'RadialMenu',
    file: 'radial_menu',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.explicit,
    summary:
        'A floating button deals its actions out along an arc, each one unwinding as it arrives.',
    approach:
        'Actions share one controller through staggered intervals. Opening uses a spring, closing a plain ease in reverse order, so the last one out is the first one home.',
    apis: [
      'AnimationController',
      'Offset.fromDirection',
      'Interval',
      'Transform',
    ],
    performance: 'One ticker. Actions are transformed, never laid out again.',
    accessibility:
        'Actions carry tooltips and leave the semantics tree while closed. The main button states whether it opens or closes the menu.',
    curve: SpringCurve(damping: 0.58),
    curveName: 'SpringCurve(damping: 0.58)',
    keywords: ['fab', 'speed dial', 'floating action button'],
    hint: 'Tap the button',
    knobs: const [
      RangeKnob('radius', 'Radius', 124, min: 90, max: 170, unit: ' px'),
      RangeKnob.ms('duration', 'Duration', 560, min: 200, max: 1500),
    ],
    demo: (context, k) => RadialMenu(
      radius: k.number('radius'),
      duration: k.ms('duration'),
      actions: [
        for (final (icon, label, color) in const [
          (Icons.photo_camera_rounded, 'Camera', Color(0xFFD9481F)),
          (Icons.mic_rounded, 'Voice note', Color(0xFFC32A5E)),
          (Icons.edit_rounded, 'Write', Color(0xFF5B4FE0)),
          (Icons.place_rounded, 'Location', Color(0xFF2C5FD6)),
        ])
          RadialAction(
            icon: icon,
            label: label,
            color: color,
            onPressed: () {},
          ),
      ],
    ),
    code: (k) =>
        '''
RadialMenu(
  radius: ${k.numCode('radius')},
  duration: ${k.msCode('duration')},
  actions: [
    RadialAction(
      icon: Icons.photo_camera_rounded,
      label: 'Camera',
      onPressed: () {},
    ),
    RadialAction(
      icon: Icons.edit_rounded,
      label: 'Write',
      onPressed: () {},
    ),
  ],
)''',
    script: (s) async {
      await s.wait(400);
      await s.tap(FloatingActionButton);
      await s.wait(1100);
      await s.tap(Icons.edit_rounded);
      await s.wait(900);
    },
  ),
  MotionEntry(
    id: 'perspective-drawer',
    name: 'Perspective drawer',
    component: 'PerspectiveDrawer',
    file: 'perspective_drawer',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'The page swings back into the screen to uncover the menu, following your finger the whole way.',
    approach:
        'An unbounded controller holds the open fraction. Drags write to it directly and releases hand their velocity to a spring. Page transform and menu stagger are both derived from that single number.',
    apis: [
      'Matrix4',
      'AnimationController.unbounded',
      'SpringSimulation',
      'GestureDetector',
    ],
    performance:
        'The page sits in a RepaintBoundary and is moved as a texture, so its complexity does not matter.',
    accessibility:
        'The closed menu is excluded from focus and semantics. While open, the page absorbs input and a tap on it closes the drawer.',
    keywords: ['side menu', 'hamburger', '3d', 'sidebar'],
    hint: 'Drag from the left edge',
    fullBleed: true,
    knobs: const [
      RangeKnob('angle', 'Angle', 0.42, min: 0, max: 0.9, decimals: 2),
      RangeKnob('scale', 'Scale', 0.8, min: 0.6, max: 1, decimals: 2),
      RangeKnob('slide', 'Slide', 0.62, min: 0.45, max: 0.8, decimals: 2),
    ],
    state: 'bool _open = false;',
    demo: (context, k) => Hold(
      false,
      (context, open, set) => PerspectiveDrawer(
        isOpen: open,
        onChanged: set,
        angle: k.number('angle'),
        scale: k.number('scale'),
        slide: k.number('slide'),
        backgroundColor: const Color(0xFF0B3D37),
        menuItems: [
          for (final (icon, label) in const [
            (Icons.home_rounded, 'Home'),
            (Icons.bookmark_rounded, 'Library'),
            (Icons.download_rounded, 'Offline'),
            (Icons.tune_rounded, 'Settings'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                children: [
                  Icon(icon, color: const Color(0xFF9FD8CB)),
                  const SizedBox(width: 14),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          child: Column(
            children: [
              DemoBar(
                'Library',
                leading: IconButton(
                  tooltip: 'Menu',
                  onPressed: () => set(!open),
                  icon: LineMorphIcon(
                    glyph: open ? LineGlyph.close : LineGlyph.menu,
                    size: 24,
                  ),
                ),
              ),
              const Expanded(child: _Tiles()),
            ],
          ),
        ),
      ),
    ),
    code: (k) =>
        '''
PerspectiveDrawer(
  isOpen: _open,
  onChanged: (open) => setState(() => _open = open),
  angle: ${k.numCode('angle', 2)},
  scale: ${k.numCode('scale', 2)},
  slide: ${k.numCode('slide', 2)},
  menuItems: const [
    ListTile(title: Text('Home')),
    ListTile(title: Text('Settings')),
  ],
  child: const Scaffold(body: Center(child: Text('Page'))),
)''',
    script: (s) async {
      await s.wait(400);
      await s.drag(const Offset(14, 210), const Offset(230, 0), ms: 700);
      await s.wait(900);
      await s.tap(const Offset(300, 220));
      await s.wait(900);
    },
  ),
  MotionEntry(
    id: 'elastic-tabs',
    name: 'Elastic tabs',
    component: 'ElasticTabBar',
    file: 'elastic_tab_bar',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.explicit,
    summary:
        'The underline stretches across both tabs like elastic, thins out, then snaps to its new width.',
    approach:
        'The indicator edges read TabController.animation through two different intervals, one leaving early and one arriving late. Because the source is the controller, it stays glued to a TabBarView during a swipe.',
    apis: [
      'TabController.animation',
      'AnimatedBuilder',
      'Interval',
      'TextPainter',
    ],
    performance:
        'Label widths are measured on build. Per-frame work is one positioned box and a colour blend per label.',
    accessibility:
        'Tabs are buttons with a selected state. With reduced motion the underline slides without stretching.',
    keywords: ['tab bar', 'underline', 'indicator', 'swipe'],
    hint: 'Tap a tab or swipe the page',
    fullBleed: true,
    knobs: const [
      RangeKnob('tension', 'Tension', 0.55, min: 0, max: 1, decimals: 2),
      RangeKnob('height', 'Indicator', 5, min: 2, max: 10, unit: ' px'),
    ],
    state: 'late final _tabs = TabController(length: 3, vsync: this);',
    demo: (context, k) => Keep(
      create: (vsync) => TabController(length: 3, vsync: vsync),
      dispose: (c) => c.dispose(),
      builder: (context, tabs) => ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: Column(
          children: [
            const SizedBox(height: 8),
            ElasticTabBar(
              controller: tabs,
              tabs: const ['Posts', 'Collections', 'About'],
              tension: k.number('tension'),
              indicatorHeight: k.number('height'),
            ),
            Expanded(
              child: TabBarView(
                controller: tabs,
                children: [
                  for (final seed in const [0, 2, 1])
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Scenery(seed),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    code: (k) =>
        '''
Column(
  children: [
    ElasticTabBar(
      controller: _tabs,
      tabs: const ['Posts', 'Collections', 'About'],
      tension: ${k.numCode('tension', 2)},
      indicatorHeight: ${k.numCode('height')},
    ),
    Expanded(
      child: TabBarView(
        controller: _tabs,
        children: const [Text('Posts'), Text('Collections'), Text('About')],
      ),
    ),
  ],
)''',
    script: (s) async {
      await s.wait(400);
      await s.tap('Collections');
      await s.wait(800);
      await s.drag(const Offset(300, 240), const Offset(-240, 0), ms: 900);
      await s.wait(700);
      await s.tap('Posts');
      await s.wait(900);
    },
  ),
  MotionEntry(
    id: 'shared-axis-route',
    name: 'Shared axis route',
    component: 'SharedAxisRoute',
    file: 'shared_axis_route',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.explicit,
    summary:
        'Fade, slide and scale page transitions in which both pages move together along one axis.',
    approach:
        'A PageRouteBuilder uses the primary animation for the arriving page and the secondary one for the page being covered. The old content is gone by 35%, so two pages of text never overlap legibly.',
    apis: ['PageRouteBuilder', 'secondaryAnimation', 'Transform', 'Opacity'],
    performance:
        'Transform and opacity only. Fading a very complex page costs a full-screen layer for a few hundred milliseconds.',
    accessibility:
        'Reduced motion keeps the fade and removes the travel. System back and route semantics behave normally.',
    curve: MotionCurves.move,
    curveName: 'MotionCurves.move',
    keywords: ['page transition', 'fade', 'slide', 'scale', 'material'],
    hint: 'Open the next page',
    fullBleed: true,
    knobs: const [
      ChoiceKnob('axis', 'Axis', SharedAxis.values, SharedAxis.horizontal),
      RangeKnob('distance', 'Travel', 48, min: 10, max: 160, unit: ' px'),
      RangeKnob.ms('duration', 'Duration', 420, max: 1500),
    ],
    demo: (context, k) => _RouteDemo(
      open: (context, builder, _) => Navigator.of(context).push(
        SharedAxisRoute<void>(
          builder: builder,
          axis: k.choice('axis'),
          distance: k.number('distance'),
          duration: k.ms('duration'),
        ),
      ),
    ),
    code: (k) =>
        '''
FilledButton(
  onPressed: () => Navigator.of(context).push(
    SharedAxisRoute<void>(
      axis: ${k.choice<SharedAxis>('axis')},
      distance: ${k.numCode('distance')},
      duration: ${k.msCode('duration')},
      builder: (context) => const Scaffold(),
    ),
  ),
  child: const Text('Next'),
)''',
    script: (s) async {
      await s.wait(500);
      await s.tap('Open');
      await s.wait(1100);
      await s.tap(BackButton);
      await s.wait(1000);
    },
  ),
  MotionEntry(
    id: 'circular-reveal-route',
    name: 'Circular reveal route',
    component: 'CircularRevealRoute',
    file: 'circular_reveal_route',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.explicit,
    summary:
        'The next page opens as a circle from the button you pressed, washed in that button\'s colour.',
    approach:
        'A CustomClipper grows a circle from the origin to the farthest corner, computed for the actual page size. A colour overlay starts opaque and clears as the circle passes, which ties the page to its trigger.',
    apis: ['PageRouteBuilder', 'CustomClipper', 'ClipPath'],
    performance:
        'The clip is dropped once the page is fully open. Clipping a page is moderately expensive, so keep the duration short.',
    accessibility: 'Falls back to a plain fade under reduced motion.',
    curve: MotionCurves.move,
    curveName: 'MotionCurves.move',
    keywords: ['page transition', 'ripple', 'clip', 'fab'],
    hint: 'Press the round button',
    fullBleed: true,
    knobs: const [
      RangeKnob.ms('duration', 'Duration', 620, min: 250, max: 1800),
      ColorKnob('color', 'Wash', Color(0xFF0C7A69)),
    ],
    demo: (context, k) => _RouteDemo(
      round: true,
      open: (context, builder, trigger) => Navigator.of(context).push(
        CircularRevealRoute<void>(
          builder: builder,
          origin: CircularRevealRoute.centerOf(trigger),
          startRadius: 28,
          color: k.color('color'),
          duration: k.ms('duration'),
        ),
      ),
    ),
    code: (k) =>
        '''
Builder(
  builder: (buttonContext) => FloatingActionButton(
    onPressed: () => Navigator.of(context).push(
      CircularRevealRoute<void>(
        origin: CircularRevealRoute.centerOf(buttonContext),
        startRadius: 28,
        color: ${k.colorCode('color')},
        duration: ${k.msCode('duration')},
        builder: (context) => const Scaffold(),
      ),
    ),
  ),
)''',
    script: (s) async {
      await s.wait(500);
      await s.tap(FloatingActionButton);
      await s.wait(1200);
      await s.tap(BackButton);
      await s.wait(1100);
    },
  ),
  MotionEntry(
    id: 'container-transform',
    name: 'Container transform',
    component: 'ContainerMorph',
    file: 'container_morph',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'A card becomes the page it links to. Bounds, corners and colour move as one surface.',
    approach:
        'A transparent PageRoute draws a Material whose rectangle runs from the card to the full screen. Both contents are laid out at their final size and scaled to the moving width, so text never re-wraps mid-transition.',
    apis: ['PageRoute', 'Rect.lerp', 'OverflowBox', 'Material'],
    performance:
        'The card content is dropped once the page has faded in. The page is built once and only scaled.',
    accessibility:
        'The card is a normal ink-well button. System back reverses the transform.',
    curve: MotionCurves.move,
    curveName: 'MotionCurves.move',
    keywords: ['shared element', 'open container', 'card', 'detail'],
    hint: 'Open a card',
    fullBleed: true,
    knobs: const [
      RangeKnob.ms('duration', 'Duration', 520, min: 200, max: 1800),
      RangeKnob('radius', 'Card radius', 22, min: 0, max: 40, unit: ' px'),
    ],
    demo: (context, k) => ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final (seed, title, place) in const [
          (1, 'Fjord cabins', 'Norway'),
          (0, 'Desert tents', 'Morocco'),
          (4, 'River huts', 'Laos'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ContainerMorph(
              duration: k.ms('duration'),
              closedRadius: k.number('radius'),
              closedColor: Theme.of(context).colorScheme.surface,
              closedBuilder: (context, _) => SizedBox(
                height: 116,
                child: Row(
                  children: [
                    SizedBox(width: 116, child: Scenery(seed)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 19,
                              letterSpacing: -0.3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(place),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              openBuilder: (context, close) =>
                  _Detail(seed: seed, title: title, onBack: close),
            ),
          ),
      ],
    ),
    code: (k) =>
        '''
ContainerMorph(
  duration: ${k.msCode('duration')},
  closedRadius: ${k.numCode('radius')},
  closedBuilder: (context, open) => const ListTile(title: Text('Fjord cabins')),
  openBuilder: (context, close) => Scaffold(
    appBar: AppBar(leading: BackButton(onPressed: close)),
  ),
)''',
    script: (s) async {
      await s.wait(500);
      await s.tap('Desert tents');
      await s.wait(1300);
      await s.tap(BackButton);
      await s.wait(1000);
    },
  ),
  MotionEntry(
    id: 'arc-hero',
    name: 'Arc hero',
    component: 'ArcHero',
    file: 'arc_hero',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.explicit,
    summary:
        'A shared element that travels on an arc, lifts off the page at the midpoint and lands softly.',
    approach:
        'Wraps Hero with an eased MaterialRectArcTween and a flight shuttle that blends the corner radii of both ends and raises a shadow in proportion to the height of the arc.',
    apis: ['Hero', 'MaterialRectArcTween', 'flightShuttleBuilder'],
    performance:
        'One child in flight on the overlay, the same as a plain Hero.',
    accessibility:
        'Hero semantics are unchanged. The route decides the duration, so use a fade route where motion is reduced.',
    curve: MotionCurves.move,
    curveName: 'MotionCurves.move',
    keywords: ['shared element', 'transition', 'image'],
    hint: 'Tap a picture',
    fullBleed: true,
    knobs: const [
      RangeKnob('elevation', 'Lift', 18, min: 0, max: 40, unit: ' px'),
      RangeKnob('radius', 'Thumb radius', 20, min: 0, max: 60, unit: ' px'),
    ],
    demo: (context, k) => ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          const DemoBar('Postcards'),
          Expanded(
            child: GridView.count(
              crossAxisCount: 3,
              padding: const EdgeInsets.all(14),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: [
                for (var i = 0; i < 9; i++)
                  Semantics(
                    button: true,
                    label: 'Postcard ${i + 1}',
                    child: GestureDetector(
                      key: ValueKey('thumb$i'),
                      onTap: () => Navigator.of(context).push(
                        SharedAxisRoute<void>(
                          axis: SharedAxis.fadeThrough,
                          duration: const Duration(milliseconds: 560),
                          builder: (context) => Material(
                            color: Theme.of(context).colorScheme.surface,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const DemoBar('', leading: BackButton()),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    16,
                                  ),
                                  child: SizedBox(
                                    height: 230,
                                    width: double.infinity,
                                    child: ArcHero(
                                      tag: 'card$i',
                                      elevation: k.number('elevation'),
                                      radius: 30,
                                      child: Scenery(i),
                                    ),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 20),
                                  child: Text(
                                    'Wish you were here',
                                    style: TextStyle(
                                      fontSize: 23,
                                      letterSpacing: -0.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      child: ArcHero(
                        tag: 'card$i',
                        elevation: k.number('elevation'),
                        radius: k.number('radius'),
                        child: Scenery(i),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    code: (k) =>
        '''
// Use the same tag on both routes.
ArcHero(
  tag: 'postcard-7',
  radius: ${k.numCode('radius')},
  elevation: ${k.numCode('elevation')},
  child: Image.asset('assets/postcard.jpg', fit: BoxFit.cover),
)''',
    script: (s) async {
      await s.wait(400);
      await s.tap('thumb5');
      await s.wait(1200);
      await s.tap(BackButton);
      await s.wait(1000);
    },
  ),
  MotionEntry(
    id: 'drag-to-dismiss',
    name: 'Drag to dismiss route',
    component: 'DragDismissRoute',
    file: 'drag_dismiss_route',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'Pull a page down to shrink it and see what is behind. Let go early and it springs back; keep going and it leaves.',
    approach:
        'The route is translucent and draws its own dim. Two unbounded controllers track the drag; scale, corner radius and dim are all functions of its distance. Past the threshold the route pops from wherever the page is.',
    apis: ['PageRoute', 'SpringSimulation', 'GestureDetector', 'Listener'],
    performance:
        'The page moves as one layer. The previous route stays alive underneath, which is the cost of being able to peek at it.',
    accessibility:
        'The gesture is an addition. Keep a visible back or close button on the page, as the demo does.',
    keywords: ['interactive back', 'swipe back', 'modal', 'gesture', 'pull'],
    hint: 'Open it, then pull it down',
    fullBleed: true,
    knobs: const [
      RangeKnob('distance', 'Threshold', 140, min: 60, max: 240, unit: ' px'),
      RangeKnob('scale', 'Smallest scale', 0.72, min: 0.4, max: 1, decimals: 2),
    ],
    demo: (context, k) => _RouteDemo(
      open: (context, _, _) => Navigator.of(context).push(
        DragDismissRoute<void>(
          dismissDistance: k.number('distance'),
          minScale: k.number('scale'),
          builder: (context) => _Detail(
            seed: 2,
            title: 'Evening swim',
            onBack: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    ),
    code: (k) =>
        '''
FilledButton(
  onPressed: () => Navigator.of(context).push(
    DragDismissRoute<void>(
      dismissDistance: ${k.numCode('distance')},
      minScale: ${k.numCode('scale', 2)},
      builder: (context) => const Scaffold(),
    ),
  ),
  child: const Text('Open'),
)''',
    script: (s) async {
      await s.wait(300);
      await s.tap('Open');
      await s.wait(800);
      await s.drag(const Offset(180, 100), const Offset(20, 90), ms: 520);
      await s.wait(600);
      await s.drag(const Offset(180, 100), const Offset(-30, 190), ms: 700);
      await s.wait(900);
    },
  ),
  MotionEntry(
    id: 'page-effects',
    name: 'Page effects',
    component: 'EffectPageView',
    file: 'page_effects',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'Swipe between pages as faces of a cube, as sinking layers, or as records in a rack.',
    approach:
        'A normal PageView supplies the physics. Each page reads its distance from centre and turns it into a perspective matrix. The cube hinges on the shared edge and shades faces as they turn away.',
    apis: ['PageView', 'PageController', 'Matrix4.rotateY', 'AnimatedBuilder'],
    performance:
        'Pages are repaint boundaries, so turning them only recomposites. Two pages are visible at a time, three in the carousel.',
    accessibility:
        'Reduced motion falls back to a plain PageView, with the same scroll semantics.',
    keywords: ['cube', 'carousel', 'depth', 'gesture', 'pager', '3d'],
    hint: 'Swipe sideways',
    fullBleed: true,
    knobs: const [
      ChoiceKnob('effect', 'Effect', PageEffect.values, PageEffect.cube),
      RangeKnob(
        'perspective',
        'Perspective',
        1.2,
        min: 0.2,
        max: 3,
        decimals: 1,
      ),
    ],
    demo: (context, k) => EffectPageView(
      effect: k.choice('effect'),
      perspective: k.number('perspective') / 1000,
      itemCount: 5,
      itemBuilder: (context, i) => Padding(
        padding: k.choice<PageEffect>('effect') == PageEffect.carousel
            ? const EdgeInsets.symmetric(vertical: 50)
            : EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            k.choice<PageEffect>('effect') == PageEffect.carousel ? 26 : 0,
          ),
          child: Scenery(
            i,
            child: Align(
              alignment: const Alignment(-0.85, 0.85),
              child: Text(
                const ['Dusk', 'Fjord', 'Violet hour', 'Blossom', 'Valley'][i],
                style: const TextStyle(
                  fontSize: 38,
                  letterSpacing: -1.2,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    code: (k) =>
        '''
EffectPageView(
  effect: ${k.choice<PageEffect>('effect')},
  perspective: ${(k.number('perspective') / 1000).toStringAsFixed(4)},
  itemCount: 3,
  itemBuilder: (context, index) => ColoredBox(
    color: Colors.primaries[index],
    child: Center(child: Text('Page \$index')),
  ),
)''',
    script: (s) async {
      await s.wait(300);
      await s.drag(const Offset(320, 200), const Offset(-280, 0), ms: 1200);
      await s.wait(500);
      await s.drag(const Offset(320, 200), const Offset(-280, 0), ms: 900);
      await s.wait(700);
    },
  ),
];

/// Page content behind the navigation bars.
class _Pages extends StatelessWidget {
  const _Pages({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) => Center(
    child: AnimatedSwitcher(
      duration: Motion.duration(context, const Duration(milliseconds: 320)),
      child: Text(
        const ['Home', 'Search', 'Saved', 'You', 'More'][index],
        key: ValueKey(index),
        style: TextStyle(
          fontSize: 48,
          letterSpacing: -2,
          fontWeight: FontWeight.w800,
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.32),
        ),
      ),
    ),
  );
}

class _Tiles extends StatelessWidget {
  const _Tiles();

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 2,
    padding: const EdgeInsets.all(16),
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    physics: const NeverScrollableScrollPhysics(),
    children: [
      for (var i = 0; i < 4; i++)
        ClipRRect(borderRadius: BorderRadius.circular(18), child: Scenery(i)),
    ],
  );
}

/// First page and trigger shared by the route demos.
class _RouteDemo extends StatelessWidget {
  const _RouteDemo({required this.open, this.round = false});
  final void Function(
    BuildContext context,
    WidgetBuilder page,
    BuildContext trigger,
  )
  open;
  final bool round;

  @override
  Widget build(BuildContext context) {
    Widget page(BuildContext context) => _Detail(
      seed: 1,
      title: 'Morning ferry',
      onBack: () => Navigator.of(context).pop(),
    );
    final trigger = Builder(
      builder: (trigger) => round
          ? FloatingActionButton(
              heroTag: null,
              shape: const CircleBorder(),
              elevation: 2,
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              tooltip: 'Open',
              onPressed: () => open(context, page, trigger),
              child: const Icon(Icons.arrow_forward_rounded),
            )
          : FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(120, 50)),
              onPressed: () => open(context, page, trigger),
              child: const Text('Open'),
            ),
    );
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const DemoBar('Departures'),
              for (final (time, place) in const [
                ('06:40', 'Harbour'),
                ('07:15', 'North pier'),
                ('08:05', 'Lighthouse'),
                ('09:30', 'Old town'),
              ])
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 11, 20, 11),
                  child: Row(
                    children: [
                      Text(
                        time,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Text(
                          place,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          Align(alignment: const Alignment(0.88, 0.88), child: trigger),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({
    required this.seed,
    required this.title,
    required this.onBack,
  });
  final int seed;
  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          height: math.min(230, MediaQuery.sizeOf(context).height * 0.58),
          child: Stack(
            children: [
              Positioned.fill(child: Scenery(seed)),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Material(
                  color: Colors.white.withValues(alpha: 0.9),
                  shape: const CircleBorder(),
                  child: BackButton(color: Colors.black, onPressed: onBack),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 26,
                  letterSpacing: -0.7,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Bring a jumper. The top deck is colder than it looks, and the good seats go early.',
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
