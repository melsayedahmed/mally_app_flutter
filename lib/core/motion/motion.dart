import 'package:material_ui/material_ui.dart';

/// Mally's motion tokens, from the web's (`index.css`: fade-in 160 ms,
/// fade-up 220 ms, sheet-in 260 ms, ease-out-soft) and stretched slightly for
/// touch. Every animation goes through [MotionContext.motion], so the system's
/// "remove animations" setting turns them off everywhere at once.
abstract final class Motion {
  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 240);
  static const slow = Duration(milliseconds: 420);
  static const value = Duration(milliseconds: 750);
  static const entrance = Duration(milliseconds: 700);

  /// cubic-bezier(0.2, 0.8, 0.2, 1) — the web's `--ease-out-soft`.
  static const easeOutSoft = Cubic(0.2, 0.8, 0.2, 1);

  /// For values counting up: quick start, long settle.
  static const settle = Cubic(0.16, 1, 0.3, 1);
}

extension MotionContext on BuildContext {
  /// True when the user asked the system to remove animations.
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;

  /// [duration], or zero under reduced motion.
  Duration motion(Duration duration) => reduceMotion ? Duration.zero : duration;
}
