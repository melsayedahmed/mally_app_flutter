import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../motion/pressable.dart';

/// The notice every demo screen carries — what is not real — plus the review
/// switches (language, theme) so both directions and both themes can be checked.
class DemoNotice extends StatelessWidget {
  const DemoNotice({super.key, required this.message, this.languageSwitch = true});

  /// Arabic key for `context.t`.
  final String message;

  /// Off where the screen already has its own language switch (sign-in).
  final bool languageSwitch;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final settings = SettingsScope.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: p.warningSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.warning.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.flaskConical, size: 16, color: p.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '${context.t('بيانات تجريبية')} · ', style: const TextStyle(fontWeight: FontWeight.w800)),
                TextSpan(text: context.t(message)),
              ]),
              style: TextStyle(fontSize: 11.5, height: 1.45, color: p.warning),
            ),
          ),
          if (languageSwitch)
            _ReviewSwitch(
              tooltip: context.isEnglish ? 'العربية' : 'English',
              onTap: settings.toggleLanguage,
              child: Text(context.isEnglish ? 'ع' : 'EN', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.text)),
            ),
          _ReviewSwitch(
            tooltip: '${context.t('المظهر')}: ${context.t(p.isDark ? 'فاتح' : 'داكن')}',
            onTap: () => settings.toggleTheme(p.isDark ? Brightness.dark : Brightness.light),
            child: Icon(p.isDark ? LucideIcons.sun : LucideIcons.moon, size: 16, color: p.text),
          ),
        ],
      ),
    );
  }
}

class _ReviewSwitch extends StatelessWidget {
  const _ReviewSwitch({required this.tooltip, required this.child, required this.onTap});

  final String tooltip;
  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Pressable(
          onTap: onTap,
          haptic: PressHaptic.selection,
          scale: 0.9,
          semanticLabel: tooltip,
          child: SizedBox.square(dimension: 44, child: Center(child: child)),
        ),
      );
}
