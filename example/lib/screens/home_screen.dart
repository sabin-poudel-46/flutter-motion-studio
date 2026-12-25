import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../catalog/catalog.dart';
import '../widgets/marks.dart';
import '../widgets/motion_stage.dart';
import '../widgets/spacing_chart.dart';
import '../widgets/theme_switch.dart';
import 'detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _search = TextEditingController();
  MotionCategory? _category;
  Complexity? _complexity;
  Technique? _technique;
  bool _art = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _filtered =>
      _search.text.trim().isNotEmpty ||
      _category != null ||
      _art ||
      _complexity != null ||
      _technique != null;

  bool _matches(MotionEntry e, {bool anyCategory = false}) =>
      (anyCategory ||
          (_category == null || e.category == _category) &&
              (!_art || e.category.isArt)) &&
      (_complexity == null || e.complexity == _complexity) &&
      (_technique == null || e.technique == _technique) &&
      e.matches(_search.text);

  void _clear() => setState(() {
    _search.clear();
    _category = null;
    _art = false;
    _complexity = null;
    _technique = null;
  });

  void _open(MotionEntry entry) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      SharedAxisRoute<void>(
        axis: SharedAxis.depth,
        settings: RouteSettings(name: '/${entry.id}'),
        builder: (_) => DetailScreen(entry: entry),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = catalog.where(_matches).toList();
    final query = _search.text;
    if (query.trim().isNotEmpty) {
      final order = {
        for (final (i, e) in results.indexed) e: (e.relevance(query), i),
      };
      results.sort((a, b) {
        final (scoreA, indexA) = order[a]!;
        final (scoreB, indexB) = order[b]!;
        return scoreA == scoreB ? indexA - indexB : scoreB - scoreA;
      });
    }
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 880;
          final gutter = ((box.maxWidth - 1240) / 2).clamp(
            wide ? 40.0 : 16.0,
            double.infinity,
          );
          final inner = box.maxWidth - gutter * 2;
          final columns = (inner / 290).ceil().clamp(2, 5);
          final gap = wide ? 24.0 : 12.0;
          final tile = (inner - gap * (columns - 1)) / columns;
          final grid = SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: wide ? 16 : 14,
            mainAxisExtent:
                tile / stageSize.aspectRatio +
                MediaQuery.textScalerOf(context).scale(20) * 2.1 +
                18,
          );
          Widget entries(List<MotionEntry> list) => SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            sliver: SliverGrid.builder(
              gridDelegate: grid,
              itemCount: list.length,
              itemBuilder: (context, i) => EntryCard(
                key: ValueKey(list[i].id),
                entry: list[i],
                onTap: () => _open(list[i]),
              ),
            ),
          );

          return CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: _Masthead(gutter: gutter, wide: wide),
              ),
              PinnedHeaderSliver(
                child: _FilterBar(
                  gutter: gutter,
                  wide: wide,
                  search: _search,
                  category: _category,
                  count: (c) => catalog
                      .where(
                        (e) =>
                            _matches(e, anyCategory: true) &&
                            (c == null || e.category == c),
                      )
                      .length,
                  onCategory: (c) => setState(() {
                    _category = c;
                    _art = false;
                  }),
                  art: _art,
                  artCount: catalog
                      .where(
                        (e) =>
                            e.category.isArt && _matches(e, anyCategory: true),
                      )
                      .length,
                  onArt: () => setState(() {
                    _art = !_art;
                    _category = null;
                  }),
                ),
              ),
              SliverToBoxAdapter(
                child: _Refine(
                  gutter: gutter,
                  results: results.length,
                  complexity: _complexity,
                  technique: _technique,
                  onComplexity: (c) => setState(() => _complexity = c),
                  onTechnique: (t) => setState(() => _technique = t),
                ),
              ),
              if (results.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: EmptyState(
                      title: 'No animation matches that',
                      message:
                          'Try a broader word such as button, 3d or loading.',
                      color: const Color(0xFFF0A95B),
                      accentColor: pencil,
                      action: FilledButton(
                        onPressed: _clear,
                        child: const Text('Clear filters'),
                      ),
                    ),
                  ),
                )
              else if (_filtered)
                entries(results)
              else
                for (final category in categories) ...[
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      category.index == 0 ? 8 : 56,
                      gutter,
                      18,
                    ),
                    sliver: SliverToBoxAdapter(child: _SectionTitle(category)),
                  ),
                  entries([
                    for (final e in results)
                      if (e.category == category) e,
                  ]),
                ],
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(gutter, 64, gutter, 40),
                  child: const _Footer(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Masthead extends StatefulWidget {
  const _Masthead({required this.gutter, required this.wide});
  final double gutter;
  final bool wide;

  @override
  State<_Masthead> createState() => _MastheadState();
}

class _MastheadState extends State<_Masthead> {
  static const _curves = <(String, Curve)>[
    ('Move', MotionCurves.move),
    ('Enter', MotionCurves.enter),
    ('Spring', MotionCurves.spring),
  ];
  int _curve = 0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final wide = widget.wide;

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            '${catalog.length} Flutter animations to take apart and use',
            style: text.displayLarge!.copyWith(fontSize: wide ? 60 : 40),
          ),
        ),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Text(
            'Open any one to play it, slow it down, change its properties and copy the code. No packages required.',
            style: text.bodyLarge!.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );

    final chart = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: wide ? 300 : 210,
          child: SpacingChart(
            curve: _curves[_curve].$2,
            arc: true,
            duration: const Duration(milliseconds: 1500),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (i, (name, _)) in _curves.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              FilterPill(
                label: name,
                selected: i == _curve,
                onTap: () => setState(() => _curve = i),
              ),
            ],
          ],
        ),
      ],
    );

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          widget.gutter,
          14,
          widget.gutter,
          wide ? 28 : 0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Flutter Motion Studio', style: text.titleMedium),
                ),
                const ThemeSwitch(),
              ],
            ),
            SizedBox(height: wide ? 40 : 26),
            if (wide)
              Row(
                children: [
                  Expanded(flex: 10, child: copy),
                  const SizedBox(width: 56),
                  Expanded(flex: 11, child: chart),
                ],
              )
            else ...[
              copy,
              const SizedBox(height: 22),
              chart,
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.gutter,
    required this.wide,
    required this.search,
    required this.category,
    required this.count,
    required this.onCategory,
    required this.art,
    required this.artCount,
    required this.onArt,
  });

  final double gutter;
  final bool wide;
  final TextEditingController search;
  final MotionCategory? category;
  final int Function(MotionCategory? c) count;
  final ValueChanged<MotionCategory?> onCategory;
  final bool art;
  final int artCount;
  final VoidCallback onArt;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final field = TextField(
      controller: search,
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 16, letterSpacing: 0),
      decoration: InputDecoration(
        hintText: 'Search by name, use or Flutter API',
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        prefixIcon: Icon(Icons.search_rounded, color: scheme.onSurfaceVariant),
        suffixIcon: search.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: search.clear,
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(color: scheme.onSurface, width: 1.6),
        ),
      ),
    );
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + 6,
          bottom: 10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 460 : 900),
                child: field,
              ),
            ),
            const SizedBox(height: 10),
            _CategoryStrip(
              gutter: gutter,
              selected: category,
              count: count,
              onSelected: onCategory,
              art: art,
              artCount: artCount,
              onArt: onArt,
            ),
          ],
        ),
      ),
    );
  }
}

/// One row of categories that shows when there is more to either side.
class _CategoryStrip extends StatefulWidget {
  const _CategoryStrip({
    required this.gutter,
    required this.selected,
    required this.count,
    required this.onSelected,
    required this.art,
    required this.artCount,
    required this.onArt,
  });

  final double gutter;
  final MotionCategory? selected;
  final int Function(MotionCategory? c) count;
  final ValueChanged<MotionCategory?> onSelected;

  /// Whether only motion graphics are shown.
  final bool art;
  final int artCount;
  final VoidCallback onArt;

  @override
  State<_CategoryStrip> createState() => _CategoryStripState();
}

class _CategoryStripState extends State<_CategoryStrip> {
  final Map<MotionCategory?, GlobalKey> _keys = {
    for (final c in [null, ...categories]) c: GlobalKey(),
  };
  double _before = 0;
  double _after = 1;

  @override
  void didUpdateWidget(_CategoryStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pill = _keys[widget.selected]?.currentContext;
      if (!mounted || pill == null) return;
      final strip = Scrollable.of(pill).position;
      strip.ensureVisible(
        pill.findRenderObject()!,
        alignment: 0.5,
        duration: Motion.duration(context, const Duration(milliseconds: 420)),
        curve: MotionCurves.move,
      );
    });
  }

  bool _measure(ScrollMetrics m) {
    final before = (m.extentBefore / 40).clamp(0.0, 1.0);
    final after = (m.extentAfter / 40).clamp(0.0, 1.0);
    if (before != _before || after != _after) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _before = before;
          _after = after;
        });
      });
    }
    return false;
  }

  Future<void> _browse() async {
    final picked = await showModalBottomSheet<(MotionCategory?,)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 760),
      builder: (context) =>
          _CategorySheet(selected: widget.selected, count: widget.count),
    );
    if (picked != null) widget.onSelected(picked.$1);
  }

  @override
  Widget build(BuildContext context) {
    final paper = Theme.of(context).scaffoldBackgroundColor;
    Widget fade(AlignmentGeometry side, double amount) => Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: side,
          child: SizedBox(
            width: 48,
            height: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: side == Alignment.centerLeft
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  end: side == Alignment.centerLeft
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  colors: [
                    paper.withValues(alpha: amount),
                    paper.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        SizedBox(width: widget.gutter),
        IconButton(
          tooltip: 'Browse categories',
          onPressed: _browse,
          icon: const Icon(Icons.grid_view_rounded, size: 20),
        ),
        const SizedBox(width: 2),
        Expanded(
          child: Stack(
            children: [
              NotificationListener<ScrollMetricsNotification>(
                onNotification: (n) => _measure(n.metrics),
                child: NotificationListener<ScrollUpdateNotification>(
                  onNotification: (n) => _measure(n.metrics),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.only(right: widget.gutter),
                    child: Row(
                      children: [
                        for (final c in [null, ...categories]) ...[
                          Padding(
                            key: _keys[c],
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterPill(
                              label: c?.label ?? 'All',
                              selected:
                                  c == widget.selected &&
                                  !(c == null && widget.art),
                              color: c?.accent,
                              count: widget.count(c),
                              onTap: () => widget.onSelected(
                                c == widget.selected ? null : c,
                              ),
                            ),
                          ),
                          if (c == null)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterPill(
                                label: 'Motion graphics',
                                selected: widget.art,
                                count: widget.artCount,
                                onTap: widget.onArt,
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              fade(Alignment.centerLeft, _before),
              fade(Alignment.centerRight, _after),
            ],
          ),
        ),
      ],
    );
  }
}

/// Every category at once, with what it is for.
class _CategorySheet extends StatelessWidget {
  const _CategorySheet({required this.selected, required this.count});
  final MotionCategory? selected;
  final int Function(MotionCategory? c) count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 600 ? 2 : 1;
        final width = (box.maxWidth - 32 - 12 * (columns - 1)) / columns;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Wrap(
            spacing: 12,
            children: [
              for (final c in categories) ...[
                if (c == categories.first || c == MotionCategory.generative)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      12,
                      c == categories.first ? 0 : 24,
                      12,
                      6,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(
                        c.isArt ? 'Motion graphics' : 'Interface',
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                  ),
                SizedBox(
                  width: width,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    selected: c == selected,
                    selectedTileColor: theme.colorScheme.onSurface.withValues(
                      alpha: 0.07,
                    ),
                    selectedColor: theme.colorScheme.onSurface,
                    leading: SizedBox.square(
                      dimension: 14,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    minLeadingWidth: 14,
                    title: Text(c.label, style: theme.textTheme.titleMedium),
                    subtitle: Text(c.blurb),
                    trailing: Text('${count(c)}'),
                    onTap: () => Navigator.pop(context, (c,)),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Refine extends StatelessWidget {
  const _Refine({
    required this.gutter,
    required this.results,
    required this.complexity,
    required this.technique,
    required this.onComplexity,
    required this.onTechnique,
  });

  final double gutter;
  final int results;
  final Complexity? complexity;
  final Technique? technique;
  final ValueChanged<Complexity?> onComplexity;
  final ValueChanged<Technique?> onTechnique;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.fromLTRB(gutter, 2, gutter, 18),
    child: Row(
      children: [
        for (final c in Complexity.values)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterPill(
              label: c.label,
              selected: c == complexity,
              mark: (color) =>
                  ExcludeSemantics(child: ComplexityMark(c, color: color)),
              onTap: () => onComplexity(c == complexity ? null : c),
            ),
          ),
        const SizedBox(width: 14),
        for (final t in Technique.values)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterPill(
              label: t.label,
              selected: t == technique,
              mark: (color) =>
                  ExcludeSemantics(child: TechniqueMark(t, color: color)),
              onTap: () => onTechnique(t == technique ? null : t),
            ),
          ),
        const SizedBox(width: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            results == 1 ? '1 animation' : '$results animations',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.category);
  final MotionCategory category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(category.label, style: theme.textTheme.headlineMedium),
        ),
        const SizedBox(height: 4),
        Text(
          category.blurb,
          style: theme.textTheme.bodyMedium!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// A live, resting copy of the component's own stage. Loops keep looping.
class EntryCard extends StatelessWidget {
  const EntryCard({super.key, required this.entry, required this.onTap});
  final MotionEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: SpringPressable(
      onPressed: onTap,
      semanticLabel:
          '${entry.name}, ${entry.category.label}, ${entry.technique.label}, ${entry.complexity.label}',
      pressedScale: 0.97,
      tilt: 0.06,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IgnorePointer(
              child: ExcludeFocus(
                child: RepaintBoundary(
                  // Art is shown as a still, so that a screenful of moving
                  // pictures does not compete for the eye or the battery.
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      disableAnimations: entry.category.isArt ? true : null,
                    ),
                    child: MotionStage(
                      entry: entry,
                      knobs: KnobValues(entry.knobs),
                      radius: 20,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    entry.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Row(
                    children: [
                      TechniqueMark(entry.technique, size: 10),
                      const SizedBox(width: 6),
                      ComplexityMark(entry.complexity),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'MIT licensed. Every picture here is drawn in code.',
          style: theme.textTheme.bodyMedium!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        TextButton(
          onPressed: () => showLicensePage(
            context: context,
            applicationName: 'Flutter Motion Studio',
          ),
          child: const Text('Licenses'),
        ),
      ],
    );
  }
}
