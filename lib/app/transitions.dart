import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';

/// Page transitions: the new screen fades in while settling from 97% scale —
/// quiet, direction-neutral (right for RTL and LTR alike) and cheap
/// (opacity + transform only). The leaving screen dims slightly. Off under reduced motion.
class MallyPageTransitionsBuilder extends PageTransitionsBuilder {
  const MallyPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 380);

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (context.reduceMotion) return child;
    // drive(CurveTween) registers no listeners, so rebuilding the route allocates nothing that leaks.
    final incoming = animation.drive(CurveTween(curve: const Interval(0.15, 1, curve: Motion.easeOutSoft)));
    final outgoing = secondaryAnimation.drive(CurveTween(curve: Motion.easeOutSoft));
    return FadeTransition(
      opacity: Tween(begin: 1.0, end: 0.6).animate(outgoing),
      child: FadeTransition(
        opacity: incoming,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(incoming), child: child),
      ),
    );
  }
}
