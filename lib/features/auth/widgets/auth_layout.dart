import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/strings.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../ui/brand/mally_symbol.dart';
import '../../../ui/motion/entrance.dart';
import '../../../ui/motion/pressable.dart';
import '../../../ui/motion/shake.dart';
import '../../../ui/widgets/glass.dart';
import '../../../ui/widgets/surfaces.dart';

/// The account screens' frame (the approved sign-in design): the brand on its
/// own light, a large title within thumb reach of the form, one glass card,
/// then what sits below it. [shake] makes the card shake on each refusal.
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.title, required this.subtitle, required this.form, this.top, this.below = const [], this.shake = 0, this.onBack});

  final String title;
  final String subtitle;
  final Widget form;

  /// Above the card (e.g. a notice).
  final Widget? top;
  final List<Widget> below;
  final int shake;

  /// A back button at the top start (screens reached from sign-in).
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: AmbientBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gutter = constraints.maxWidth < 360 ? 16.0 : 20.0;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 20),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 32),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: EntranceScope(
                        child: AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (onBack != null)
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Tooltip(
                                    message: context.t('رجوع'),
                                    child: Pressable(
                                      onTap: onBack,
                                      scale: 0.9,
                                      semanticLabel: context.t('رجوع'),
                                      child: SizedBox.square(dimension: 44, child: Center(child: DirectionalIcon(LucideIcons.arrowLeft, size: 22, color: p.text))),
                                    ),
                                  ),
                                ),
                              SizedBox(height: onBack == null ? 12 : 0),
                              const Entrance(index: 0, child: Center(child: BrandMark())),
                              const SizedBox(height: 28),
                              Entrance(
                                index: 1,
                                child: Semantics(
                                  header: true,
                                  child: Text(title, style: TextStyle(fontSize: 28, height: 1.25, fontWeight: FontWeight.w800, color: p.textStrong, letterSpacing: -0.3)),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Entrance(index: 1, child: Text(subtitle, style: TextStyle(fontSize: 14.5, height: 1.6, color: p.textMuted))),
                              const SizedBox(height: 20),
                              if (top != null) ...[Entrance(index: 2, child: top!), const SizedBox(height: 14)],
                              Entrance(
                                index: 3,
                                child: Shake(
                                  trigger: shake,
                                  child: GlassSurface(radius: 24, padding: const EdgeInsets.fromLTRB(18, 20, 18, 18), child: form),
                                ),
                              ),
                              const SizedBox(height: 18),
                              for (var i = 0; i < below.length; i++) Entrance(index: 4 + i, child: below[i]),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The symbol on a soft brand halo, with the wordmark under it.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 68});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: context.t('مالي'),
      child: ExcludeSemantics(
        child: Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.32),
                boxShadow: [BoxShadow(color: MallyColors.brand500.withValues(alpha: p.isDark ? 0.35 : 0.28), blurRadius: 36, offset: const Offset(0, 12))],
              ),
              child: MallySymbol(size: size),
            ),
            const SizedBox(height: 12),
            // Cairo's Arabic descenders (ي) are deep: the wordmark gets its full line height plus a gap.
            Text(context.isEnglish ? 'Mally' : 'مالي', style: TextStyle(fontSize: 22, height: 1.5, fontWeight: FontWeight.w800, color: p.textStrong)),
            const SizedBox(height: 2),
            Text(context.isEnglish ? 'مالي' : 'Mally', style: TextStyle(fontSize: 12, height: 1.3, fontWeight: FontWeight.w700, color: p.textFaint, letterSpacing: 0.4)),
          ],
        ),
      ),
    );
  }
}

/// An inline text action with a 44 dp touch area.
class TextLink extends StatelessWidget {
  const TextLink({super.key, required this.label, required this.onTap, this.strong = false, this.muted = false});

  final String label;
  final VoidCallback onTap;
  final bool strong;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Pressable(
      onTap: onTap,
      scale: 0.95,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              fontSize: muted ? 12.5 : 13.5,
              fontWeight: muted ? FontWeight.w500 : (strong ? FontWeight.w800 : FontWeight.w700),
              color: muted ? p.textMuted : p.brandText,
              decoration: muted ? TextDecoration.underline : null,
              decorationColor: p.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// «English» / «العربية» — each language named in its own language, as on the web.
class LanguagePill extends StatelessWidget {
  const LanguagePill({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final settings = SettingsScope.of(context);
    final label = context.isEnglish ? 'العربية' : 'English';
    return Pressable(
      onTap: settings.toggleLanguage,
      haptic: PressHaptic.selection,
      semanticLabel: label,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: p.isDark ? const Color(0x0DFFFFFF) : Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: p.isDark ? const Color(0x17FFFFFF) : MallyColors.slate200)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.languages, size: 16, color: p.textMuted),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
          ],
        ),
      ),
    );
  }
}
