import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../motion/pressable.dart';

enum ButtonPhase { idle, loading, success }

/// The primary action (brand-600, white): 52 dp for the thumb, sinks when
/// pressed, and morphs between its label, a spinner and a check mark.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.phase = ButtonPhase.idle, this.icon, this.height = 52, this.danger = false});

  final String label;
  final VoidCallback? onPressed;
  final ButtonPhase phase;
  final IconData? icon;
  final double height;

  /// Red: an action that destroys something for good (deleting the account).
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final busy = phase != ButtonPhase.idle;
    final Widget content = switch (phase) {
      ButtonPhase.loading => const SizedBox.square(key: ValueKey('loading'), dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)),
      ButtonPhase.success => const Icon(LucideIcons.check, key: ValueKey('success'), color: Colors.white, size: 24),
      ButtonPhase.idle => Row(
          key: const ValueKey('idle'),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: Colors.white), const SizedBox(width: 8)],
            Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
          ],
        ),
    };
    return Semantics(
      button: true,
      enabled: onPressed != null && !busy,
      label: label,
      child: ExcludeSemantics(
        child: Pressable(
          onTap: busy ? null : onPressed,
          haptic: PressHaptic.light,
          scale: 0.975,
          child: AnimatedContainer(
            duration: context.motion(Motion.medium),
            curve: Motion.easeOutSoft,
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [
                  for (final c in danger ? const [MallyColors.rose500, MallyColors.rose700] : const [MallyColors.brand500, MallyColors.brand700]) onPressed == null ? c.withValues(alpha: 0.5) : c,
                ],
              ),
              boxShadow: [BoxShadow(color: (danger ? MallyColors.rose500 : MallyColors.brand600).withValues(alpha: busy ? 0.18 : 0.32), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            alignment: Alignment.center,
            child: AnimatedSwitcher(
              duration: context.motion(Motion.medium),
              switchInCurve: Motion.easeOutSoft,
              transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(animation), child: child)),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// A labelled text field: label above, a filled field whose border lights in
/// brand colour (with a soft halo) while focused, and its error underneath.
/// [ltr] keeps emails and codes left-to-right inside an Arabic form.
class MallyTextField extends StatefulWidget {
  const MallyTextField({
    super.key,
    required this.label,
    required this.controller,
    this.error,
    this.ltr = false,
    this.password = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.icon,
    this.hint,
    this.inputFormatters,
    this.maxLines = 1,
    this.maxLength,
    this.enabled = true,
    this.textAlign = TextAlign.start,
    this.trailing,
    this.style,
  });

  final String label;
  final TextEditingController controller;
  final String? error;
  final bool ltr;
  final bool password;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final IconData? icon;
  final String? hint;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final int? maxLength;
  final bool enabled;
  final TextAlign textAlign;

  /// After the text (e.g. the currency of an amount).
  final Widget? trailing;

  /// The text's style (default: 15.5, semi-bold).
  final TextStyle? style;

  @override
  State<MallyTextField> createState() => _MallyTextFieldState();
}

class _MallyTextFieldState extends State<MallyTextField> {
  late FocusNode _focus = widget.focusNode ?? FocusNode();
  bool _obscured = true;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(MallyTextField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      _focus.removeListener(_onFocus);
      if (old.focusNode == null) _focus.dispose();
      _focus = widget.focusNode ?? FocusNode();
      _focus.addListener(_onFocus);
    }
  }

  void _onFocus() {
    if (_focused != _focus.hasFocus) setState(() => _focused = _focus.hasFocus);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hasError = widget.error != null && widget.error!.isNotEmpty;
    final accent = hasError ? p.expense : MallyColors.brand500;
    final idleBorder = p.isDark ? const Color(0x1FFFFFFF) : MallyColors.slate300;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.label.isNotEmpty) ...[Text(widget.label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)), const SizedBox(height: 8)],
        AnimatedContainer(
          duration: context.motion(Motion.medium),
          curve: Motion.easeOutSoft,
          decoration: BoxDecoration(
            color: p.isDark ? const Color(0x0DFFFFFF) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _focused || hasError ? accent : idleBorder, width: _focused ? 1.6 : 1),
            boxShadow: _focused ? [BoxShadow(color: accent.withValues(alpha: 0.18), blurRadius: 0, spreadRadius: 4)] : const [],
          ),
          child: TextField(
            controller: widget.controller,
            focusNode: _focus,
            obscureText: widget.password && _obscured,
            enableSuggestions: !widget.password,
            autocorrect: false,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            autofillHints: widget.autofillHints,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            inputFormatters: widget.inputFormatters,
            maxLines: widget.password ? 1 : widget.maxLines,
            minLines: 1,
            maxLength: widget.maxLength,
            enabled: widget.enabled,
            textAlign: widget.textAlign,
            textDirection: widget.ltr || widget.password ? TextDirection.ltr : null,
            style: widget.style ?? TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: widget.enabled ? p.textStrong : p.textMuted),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              counterText: '',
              hintText: widget.hint,
              hintStyle: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: p.textFaint),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              prefixIcon: widget.icon == null
                  ? null
                  : AnimatedSwitcher(
                      duration: context.motion(Motion.fast),
                      child: Icon(widget.icon, key: ValueKey(_focused), size: 19, color: _focused ? accent : p.textFaint),
                    ),
              suffixIcon: widget.password
                  ? IconButton(
                      onPressed: () => setState(() => _obscured = !_obscured),
                      tooltip: context.t(_obscured ? 'عرض كلمة المرور' : 'إخفاء كلمة المرور'),
                      icon: AnimatedSwitcher(
                        duration: context.motion(Motion.fast),
                        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                        child: Icon(_obscured ? LucideIcons.eye : LucideIcons.eyeOff, key: ValueKey(_obscured), size: 19, color: p.textMuted),
                      ),
                    )
                  : (widget.trailing == null ? null : Padding(padding: const EdgeInsetsDirectional.only(end: 14), child: widget.trailing)),
              suffixIconConstraints: const BoxConstraints(minHeight: 24, minWidth: 24),
            ),
          ),
        ),
        AnimatedSize(
          duration: context.motion(Motion.medium),
          curve: Motion.easeOutSoft,
          alignment: AlignmentDirectional.topStart,
          child: hasError
              ? Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Row(
                    children: [
                      Icon(LucideIcons.circleAlert, size: 14, color: p.expense),
                      const SizedBox(width: 5),
                      Expanded(child: Text(widget.error!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.expense))),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// A form-level message (web FormAlert): rose for errors, emerald for success, with an icon.
class FormAlert extends StatelessWidget {
  const FormAlert({super.key, required this.message, this.success = false});

  final String message;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = success ? p.income : p.expense;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: success ? p.incomeSoft : p.expenseSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: fg.withValues(alpha: 0.25))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 3), child: Icon(success ? LucideIcons.circleCheck : LucideIcons.circleAlert, size: 16, color: fg)),
            const SizedBox(width: 8),
            Expanded(child: Text(message, style: TextStyle(fontSize: 13, height: 1.6, color: fg))),
          ],
        ),
      ),
    );
  }
}
