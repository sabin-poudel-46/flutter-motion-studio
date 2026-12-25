import 'package:material_ui/material_ui.dart';

/// Minimal app around a component.
Widget host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

/// [host] output with the platform's reduce-motion setting on.
Widget reduced(Widget app) => MediaQuery(
  data: const MediaQueryData(size: Size(800, 600), disableAnimations: true),
  child: Builder(
    builder: (context) => switch (app) {
      final MaterialApp app => MaterialApp(
        home: app.home,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
      ),
      _ => app,
    },
  ),
);

/// Owns one value, like the `State` a component is used from.
class Holder<T> extends StatefulWidget {
  const Holder(this.initial, this.builder, {super.key});
  final T initial;
  final Widget Function(T value, ValueChanged<T> set) builder;

  @override
  State<Holder<T>> createState() => _HolderState<T>();
}

class _HolderState<T> extends State<Holder<T>> {
  late T _value = widget.initial;

  @override
  Widget build(BuildContext context) =>
      widget.builder(_value, (v) => setState(() => _value = v));
}
