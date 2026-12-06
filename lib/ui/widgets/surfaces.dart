import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';

/// A small rounded square holding an icon, tinted by meaning (income, expense, brand, neutral).
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, required this.background, required this.foreground, this.size = 40, this.iconSize = 19, this.radius = 13});

  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(radius)),
          alignment: Alignment.center,
          child: Icon(icon, size: iconSize, color: foreground),
        ),
      );
}

/// An icon that points the reading way: drawn as is in LTR, mirrored in RTL
/// (chevrons, "go" arrows). Financial up / down arrows must not use it.
class DirectionalIcon extends StatelessWidget {
  const DirectionalIcon(this.icon, {super.key, this.size, this.color});

  final IconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(icon, size: size, color: color);
    return Directionality.of(context) == TextDirection.rtl ? Transform.flip(flipX: true, child: glyph) : glyph;
  }
}

/// Badge with a dot, so meaning never depends on colour alone (web Badge / status pill).
class DotBadge extends StatelessWidget {
  const DotBadge({super.key, required this.label, required this.background, required this.foreground, this.height = 24, this.fontSize = 11.5});

  final String label;
  final Color background;
  final Color foreground;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: height / 2.4),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(height)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 6, height: 6, decoration: BoxDecoration(color: foreground, shape: BoxShape.circle)),
            SizedBox(width: height / 4),
            Text(label, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700, color: foreground, height: 1.2)),
          ],
        ),
      );
}

/// A rounded progress bar (budget usage, expenses against income, level
/// progress) that grows to its value when it appears and glides on change.
class UsageBar extends StatelessWidget {
  const UsageBar({super.key, required this.fraction, required this.color, this.height = 8, this.semanticLabel, this.delay = Duration.zero});

  /// 0–1+ (clamped for drawing only — a presentation ratio, never a financial figure).
  final double fraction;
  final Color color;
  final double height;
  final String? semanticLabel;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final target = fraction.clamp(0.0, 1.0);
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: ColoredBox(
          color: context.palette.neutralSoft,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: target),
            duration: context.motion(Motion.slow + const Duration(milliseconds: 280) + delay),
            curve: Interval(delay.inMilliseconds / (Motion.slow.inMilliseconds + 280 + delay.inMilliseconds), 1, curve: Motion.settle),
            builder: (context, value, _) => Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(widthFactor: value, heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)))),
            ),
          ),
        ),
      ),
    );
    return semanticLabel == null ? ExcludeSemantics(child: bar) : Semantics(label: semanticLabel, value: '${(target * 100).round()}%', child: ExcludeSemantics(child: bar));
  }
}
