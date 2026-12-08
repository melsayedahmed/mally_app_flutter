import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../motion/pressable.dart';

/// A choice among several (chips that wrap): brand-tinted when selected, a check after the label.
class ChoicePill extends StatelessWidget {
  const ChoicePill({super.key, required this.label, required this.selected, required this.onTap, this.dot, this.icon});

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color? dot;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        scale: 0.95,
        haptic: PressHaptic.selection,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: context.motion(Motion.fast),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? p.brandSoft : (p.isDark ? const Color(0x0AFFFFFF) : Colors.white),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? (p.isDark ? MallyColors.brand400 : MallyColors.brand500) : (p.isDark ? const Color(0x17FFFFFF) : MallyColors.slate200)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dot != null) ...[SizedBox.square(dimension: 9, child: DecoratedBox(decoration: BoxDecoration(color: dot, shape: BoxShape.circle))), const SizedBox(width: 7)],
              if (icon != null) ...[Icon(icon, size: 15, color: selected ? p.brandText : p.textMuted), const SizedBox(width: 6)],
              // A long label («InstaPay · البنك الأهلي المصري •••• 4821») ends in «…» within the screen's width.
              Flexible(child: ExcludeSemantics(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: selected ? p.brandText : p.text)))),
              if (selected) ...[const SizedBox(width: 6), Icon(LucideIcons.check, size: 15, color: p.brandText)],
            ],
          ),
        ),
      ),
    );
  }
}

/// A labelled group of [ChoicePill]s.
class ChoiceGroup extends StatelessWidget {
  const ChoiceGroup({super.key, required this.label, required this.children, this.error});

  final String label;
  final List<Widget> children;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label.isNotEmpty) ...[ExcludeSemantics(child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text))), const SizedBox(height: 10)],
          Wrap(spacing: 8, runSpacing: 8, children: children),
          if (error != null) ...[
            const SizedBox(height: 7),
            Row(children: [Icon(LucideIcons.circleAlert, size: 14, color: p.expense), const SizedBox(width: 5), Expanded(child: Text(error!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.expense)))]),
          ],
        ],
      ),
    );
  }
}

/// A large selectable card (icon, title, hint) — for picking what matters (onboarding, types).
class SelectTile extends StatelessWidget {
  const SelectTile({super.key, required this.icon, required this.title, required this.selected, required this.onTap, this.hint, this.multi = true});

  final IconData icon;
  final String title;
  final String? hint;
  final bool selected;
  final VoidCallback onTap;

  /// A checkbox (several may be chosen) or a radio (one).
  final bool multi;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        scale: 0.98,
        haptic: PressHaptic.selection,
        semanticLabel: title,
        child: AnimatedContainer(
          duration: context.motion(Motion.fast),
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? p.brandSoft : (p.isDark ? const Color(0x0AFFFFFF) : Colors.white),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? (p.isDark ? MallyColors.brand400 : MallyColors.brand500) : (p.isDark ? const Color(0x17FFFFFF) : MallyColors.slate200), width: selected ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: selected ? (p.isDark ? const Color(0x2914A383) : Colors.white) : p.neutralSoft, borderRadius: BorderRadius.circular(13)),
                child: Icon(icon, size: 20, color: selected ? p.brandText : p.textMuted),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(child: Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.textStrong))),
                    if (hint != null) Text(hint!, style: TextStyle(fontSize: 12, height: 1.4, color: p.textMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: context.motion(Motion.fast),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: selected ? MallyColors.brand600 : Colors.transparent,
                  shape: multi ? BoxShape.rectangle : BoxShape.circle,
                  borderRadius: multi ? BorderRadius.circular(7) : null,
                  border: Border.all(color: selected ? MallyColors.brand600 : (p.isDark ? const Color(0x33FFFFFF) : MallyColors.slate300), width: 1.5),
                ),
                child: selected ? const Icon(LucideIcons.check, size: 14, color: Colors.white) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A setting with a switch: the whole row toggles it.
class ToggleRow extends StatelessWidget {
  const ToggleRow({super.key, required this.title, required this.value, required this.onChanged, this.subtitle, this.icon});

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return MergeSemantics(
      child: Pressable(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        scale: 0.99,
        haptic: PressHaptic.selection,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                if (icon != null) ...[Icon(icon, size: 19, color: p.textMuted), const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: onChanged == null ? p.textMuted : p.text)),
                      if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12, height: 1.4, color: p.textMuted)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Switch.adaptive(value: value, onChanged: onChanged, activeTrackColor: MallyColors.brand600),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two to four options side by side (a segmented control): the chosen one on a sliding light.
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.value, required this.onChanged});

  /// Value → label.
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final index = options.indexWhere((o) => o.$1 == value);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.isDark ? const Color(0x0DFFFFFF) : MallyColors.slate100, borderRadius: BorderRadius.circular(16)),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth / options.length;
          return Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: context.motion(Motion.medium),
                curve: Motion.easeOutSoft,
                start: w * (index < 0 ? 0 : index),
                top: 0,
                bottom: 0,
                width: w,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.isDark ? const Color(0xFF1E252D) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: p.isDark ? null : const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
                  ),
                ),
              ),
              Row(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                children: [
                  for (final (v, label) in options)
                    Expanded(
                      child: Semantics(
                        selected: v == value,
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onChanged(v),
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: context.motion(Motion.fast),
                              style: TextStyle(fontFamily: 'Cairo', fontSize: 13.5, fontWeight: v == value ? FontWeight.w800 : FontWeight.w600, color: v == value ? p.textStrong : p.textMuted),
                              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
