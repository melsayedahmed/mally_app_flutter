import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';

enum PressHaptic { none, selection, light }

/// Touch feedback for cards, tiles and buttons: the element sinks slightly
/// while pressed (scale only — cheap, no relayout) and can tick a haptic.
/// Rebuilds only itself; [child] is built once.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap, this.scale = 0.97, this.haptic = PressHaptic.none, this.semanticLabel, this.button = true});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final PressHaptic haptic;
  final String? semanticLabel;
  final bool button;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  void _tap() {
    switch (widget.haptic) {
      case PressHaptic.selection:
        HapticFeedback.selectionClick();
      case PressHaptic.light:
        HapticFeedback.lightImpact();
      case PressHaptic.none:
        break;
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: widget.button && enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: enabled ? _tap : null,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: context.motion(Motion.fast),
          curve: Motion.easeOutSoft,
          child: widget.child,
        ),
      ),
    );
  }
}
