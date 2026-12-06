import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import 'form_controls.dart';
import 'glass.dart';

/// A loading placeholder shape (web Skeleton).
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.radius = 10});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: context.palette.isDark ? const Color(0x14FFFFFF) : MallyColors.slate200.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(radius)),
      );
}

/// One shimmer for a whole group of [SkeletonBox]es: a soft light sweeps across
/// (single controller, one shader, its own layer). Static under reduced motion.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final highlight = context.palette.isDark ? const Color(0x24FFFFFF) : const Color(0x99FFFFFF);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          final x = -1.5 + 3 * _controller.value;
          return ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment(x - 0.6, 0),
              end: Alignment(x + 0.6, 0),
              colors: [Colors.transparent, highlight, Colors.transparent],
            ).createShader(rect),
            child: child,
          );
        },
      ),
    );
  }
}

/// Empty and error states (web EmptyState / ErrorState): icon, title, text, one action.
class StateMessage extends StatelessWidget {
  const StateMessage({super.key, required this.icon, required this.title, this.description, this.actionLabel, this.onAction, this.tone = StateTone.neutral});

  final IconData icon;
  final String title;
  final String? description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final StateTone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (tone) {
      StateTone.error => (p.expenseSoft, p.expense),
      StateTone.brand => (p.brandSoft, p.brandText),
      StateTone.neutral => (p.raised, p.textMuted),
    };
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      child: Column(
        children: [
          Container(width: 56, height: 56, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)), child: Icon(icon, color: fg, size: 26)),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong)),
          if (description != null) ...[
            const SizedBox(height: 6),
            Text(description!, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.6, color: p.textMuted)),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: 18),
            PrimaryButton(label: actionLabel!, onPressed: onAction, icon: tone == StateTone.error ? LucideIcons.refreshCw : LucideIcons.plus),
          ],
        ],
      ),
    );
  }
}

enum StateTone { neutral, brand, error }

/// Shown where something exists in the app but not yet in this build.
void showLaterPhase(BuildContext context) {
  final color = Theme.of(context).snackBarTheme.contentTextStyle?.color;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1800),
        content: Row(
          children: [
            Icon(LucideIcons.clock, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(context.t('غير متاح في هذه المرحلة'))),
          ],
        ),
      ),
    );
}
