import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../ui/widgets/glass.dart';
import '../parity/parity_kit.dart' show openExternal;
import '../planning/common.dart' show PlanningScaffold;
import 'privacy_screen.dart';

/// «عن المنصة» (the web's Settings → عن المنصة, AboutSection): who designed and built Mally — public professional
/// information only, the same as the web — and the privacy policy. Nothing here reads account or server data.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const name = 'مهاب محمد';
  static const nameEn = 'Mohab Mohammed';
  static const role = 'مدير المشاريع والمنتجات';
  static const roleEn = 'Project & Product Manager';
  static const subtitle = 'مطوّر واجهات أمامية ومدرّب Frontend';
  static const portfolio = 'https://mohab-mohamed.vercel.app';
  static const links = [('LinkedIn', 'https://www.linkedin.com/in/mohab-mohammed-pm/'), ('GitHub', 'https://github.com/melsayedahmed')];
  // As listed on the portfolio (the web's CREATOR.stats).
  static const stats = [('5+', 'سنوات خبرة'), ('50+', 'مشروع مكتمل'), ('200+', 'طالب تم تدريبه'), ('10+', 'شهادات معتمدة')];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final body = TextStyle(fontSize: 13.5, height: 1.7, color: p.textMuted);
    return PlanningScaffold(
      title: context.t('عن المنصة'),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom), children: [
        GlassSurface(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(LucideIcons.info, size: 17, color: p.textMuted),
              const SizedBox(width: 8),
              Expanded(child: Text(context.t('عن المطوّر'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong))),
            ]),
            Text(context.t('من صمّم «مالي» وطوّره'), style: TextStyle(fontSize: 12, color: p.textFaint)),
            const SizedBox(height: 16),
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: p.card, width: 4), boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 12, offset: Offset(0, 4))]),
                child: ClipOval(
                  // The portfolio photo is a round portrait on a white square: zoomed so the portrait fills the circle.
                  child: Transform.scale(
                    scale: 1.18,
                    child: Image.asset(
                      'assets/about/creator.webp',
                      fit: BoxFit.cover,
                      semanticLabel: context.t('صورة {0}', [context.t(name)]),
                      errorBuilder: (_, _, _) => Container(
                        color: p.brandSoft,
                        alignment: Alignment.center,
                        child: Text(context.t('م'), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: p.brandText)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(context.t(name), textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.textStrong)),
            Text(context.t(role), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.brandText)),
            Text(context.t(subtitle), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: p.textMuted)),
            Text('$nameEn · $roleEn', textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11.5, color: p.textFaint)),
            const SizedBox(height: 14),
            Text(context.t('مدير مشاريع ومطوّر واجهات أمامية ومدرّب Frontend، أركّز على بناء منتجات رقمية عالية الجودة وقابلة للتوسع، وأساعد الفرق على تحويل الأفكار إلى برمجيات حقيقية.'), style: body),
            const SizedBox(height: 6),
            Text(context.t('أقود المشاريع من التخطيط والتنفيذ حتى التسليم، وأجمع بين المعرفة التقنية والتفكير في المنتج والقيادة، مع اهتمام واضح بتجربة المستخدم.'), style: body),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.4,
              children: [
                for (final (value, label) in stats)
                  Container(
                    decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(14)),
                    alignment: Alignment.center,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(value, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.textStrong)),
                      Text(context.t(label), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                    ]),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${context.t('صُمّمت هذه المنصة وطُوّرت بواسطة')} '),
                TextSpan(text: context.t(name), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
                const TextSpan(text: '.'),
              ]),
              style: TextStyle(fontSize: 13, color: p.textMuted),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: () => openExternal(context, portfolio), icon: const Icon(LucideIcons.externalLink, size: 16), label: Text(context.t('زيارة معرض أعمالي'))),
            const SizedBox(height: 8),
            Row(children: [
              for (final (label, url) in links) ...[
                if (label != links.first.$1) const SizedBox(width: 8),
                Expanded(child: OutlinedButton.icon(onPressed: () => openExternal(context, url), icon: const Icon(LucideIcons.link, size: 15), label: Text(label))),
              ],
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        GlassSurface(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(LucideIcons.shieldCheck, size: 17, color: p.textMuted),
              const SizedBox(width: 8),
              Expanded(child: Text(context.t('الخصوصية'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong))),
            ]),
            Text(context.t('ما نجمعه من بيانات، ومع من نشاركه، وكيف تتحكم فيه'), style: TextStyle(fontSize: 12, color: p.textFaint)),
            const SizedBox(height: 10),
            Text(context.t('يمكنك تصدير بياناتك أو حذف حسابك نهائياً في أي وقت من الإعدادات.'), style: body),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen())),
              child: Text(context.t('اقرأ سياسة الخصوصية')),
            ),
          ]),
        ),
      ]),
    );
  }
}
