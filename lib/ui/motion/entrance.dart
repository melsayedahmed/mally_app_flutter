import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';

/// One animation for a whole screen's entrance: children marked with
/// [Entrance] fade and rise in turn (staggered by [Entrance.index]). A single
/// controller drives them all through FadeTransition / Transform, so nothing
/// rebuilds per frame. Under reduced motion everything is simply shown.
class EntranceScope extends StatefulWidget {
  const EntranceScope({super.key, required this.child, this.duration = Motion.entrance});

  final Widget child;
  final Duration duration;

  @override
  State<EntranceScope> createState() => _EntranceScopeState();
}

class _EntranceScopeState extends State<EntranceScope> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.duration);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _EntranceData(animation: _controller, child: widget.child);
}

class _EntranceData extends InheritedWidget {
  const _EntranceData({required this.animation, required super.child});

  final Animation<double> animation;

  @override
  bool updateShouldNotify(_EntranceData oldWidget) => animation != oldWidget.animation;
}

/// [Entrance] for a sliver (a lazily built list): fades in on the same schedule.
class SliverEntrance extends StatefulWidget {
  const SliverEntrance({super.key, required this.index, required this.sliver});

  final int index;
  final Widget sliver;

  @override
  State<SliverEntrance> createState() => _SliverEntranceState();
}

class _SliverEntranceState extends State<SliverEntrance> {
  CurvedAnimation? _curved;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final parent = context.getInheritedWidgetOfExactType<_EntranceData>()?.animation;
    if (parent == null || _curved?.parent == parent) return;
    _curved?.dispose();
    final start = (widget.index * 0.1).clamp(0.0, 0.6);
    _curved = CurvedAnimation(parent: parent, curve: Interval(start, (start + 0.45).clamp(0.0, 1.0), curve: Motion.easeOutSoft));
  }

  @override
  void dispose() {
    _curved?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _curved == null ? widget.sliver : SliverFadeTransition(opacity: _curved!, sliver: widget.sliver);
}

class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.index, required this.child, this.rise = 14});

  /// Order of appearance (0 first). Each step starts 70 ms later in a 700 ms run.
  final int index;
  final Widget child;
  final double rise;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> {
  CurvedAnimation? _curved;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final parent = context.getInheritedWidgetOfExactType<_EntranceData>()?.animation;
    if (parent == null || _curved?.parent == parent) return;
    _curved?.dispose();
    final start = (widget.index * 0.1).clamp(0.0, 0.6);
    _curved = CurvedAnimation(parent: parent, curve: Interval(start, (start + 0.45).clamp(0.0, 1.0), curve: Motion.easeOutSoft));
  }

  @override
  void dispose() {
    _curved?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = _curved;
    if (curved == null) return widget.child;
    return FadeTransition(
      opacity: curved,
      child: AnimatedBuilder(
        animation: curved,
        child: widget.child,
        builder: (context, child) => Transform.translate(offset: Offset(0, widget.rise * (1 - curved.value)), child: child),
      ),
    );
  }
}
