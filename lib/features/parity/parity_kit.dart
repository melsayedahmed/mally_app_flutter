import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/surfaces.dart';

// Shared pieces of the screens added for parity with the web app.

/// A tappable row of a menu card: an icon, a title, an optional hint and value.
class NavRow extends StatelessWidget {
  const NavRow({super.key, required this.icon, required this.label, this.hint, this.value, this.onTap, this.danger = false, this.trailing});

  final IconData icon;
  final String label;
  final String? hint;
  final String? value;
  final VoidCallback? onTap;
  final bool danger;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: danger ? p.expenseSoft : p.neutralSoft, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 18, color: danger ? p.expense : p.textMuted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: danger ? p.expense : p.text)),
              if (hint != null) Text(hint!, style: TextStyle(fontSize: 12, height: 1.4, color: p.textFaint)),
            ]),
          ),
          if (value != null) ...[const SizedBox(width: 8), Flexible(child: Text(value!, textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textMuted)))],
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          if (onTap != null) ...[const SizedBox(width: 6), DirectionalIcon(LucideIcons.chevronRight, size: 18, color: p.textFaint)],
        ]),
      ),
    );
    if (onTap == null) return Semantics(label: label, child: row);
    return Pressable(onTap: onTap, scale: 0.985, haptic: PressHaptic.selection, semanticLabel: label, child: ExcludeSemantics(child: row));
  }
}

/// A titled card of [NavRow]s with dividers.
class MenuSection extends StatelessWidget {
  const MenuSection({super.key, required this.title, required this.rows, this.footer});

  final String title;
  final List<Widget> rows;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 8), child: Semantics(header: true, child: Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textMuted)))),
      GlassSurface(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Padding(padding: const EdgeInsetsDirectional.only(start: 62), child: Divider(height: 1, thickness: 1, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider)),
            rows[i],
          ],
        ]),
      ),
      if (footer != null) Padding(padding: const EdgeInsets.fromLTRB(6, 6, 6, 0), child: Text(footer!, style: TextStyle(fontSize: 11.5, height: 1.5, color: p.textFaint))),
    ]);
  }
}

/// Copies [text] and says so.
Future<void> copyText(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showDone(context, context.t('تم النسخ'));
}

/// Opens [url] in the phone's app for it; says so when nothing can.
Future<void> openExternal(BuildContext context, String url) async {
  try {
    final ok = await FileActions.instance.openUrl(url);
    if (!ok && context.mounted) showProblem(context, context.t('لا يوجد تطبيق على الجهاز يفتح هذا الرابط'));
  } on FileActionFailure catch (e) {
    if (context.mounted) showProblem(context, context.t(e.message));
  }
}

/// «منذ 5 دقائق» style relative time, or the date when older than a week.
String sinceLabel(BuildContext context, DateTime at) {
  final d = DateTime.now().difference(at);
  if (d.inMinutes < 1) return context.t('الآن');
  if (d.inHours < 1) return context.t('منذ {0} دقيقة', [d.inMinutes]);
  if (d.inDays < 1) return context.t('منذ {0} ساعة', [d.inHours]);
  if (d.inDays < 7) return context.t('منذ {0} يوم', [d.inDays]);
  return context.longDate(at);
}

/// A plain paragraph in a card.
class InfoCard extends StatelessWidget {
  const InfoCard({super.key, required this.text, this.icon = LucideIcons.info, this.tone});

  final String text;
  final IconData icon;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = tone ?? p.textMuted;
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: c),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted))),
      ]),
    );
  }
}
