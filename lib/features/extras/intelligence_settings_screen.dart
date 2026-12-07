import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../ui/widgets/glass.dart';
import '../investments/investments_screens.dart' show PortfolioScreen;
import '../notifications/notifications_screen.dart' show NotificationSettingsScreen;
import '../parity/parity_kit.dart' show sinceLabel;
import '../planning/common.dart';
import '../smart/ai_screen.dart' show AiScreen;

/// «إعدادات الذكاء» (web /investments/intelligence/settings), read only: the settings and
/// fixed rules the Investment Intelligence pages rely on, and where each is changed. The
/// fixed rules come from packages/shared (assets/intel_rules.json); nothing is stored here.
class IntelligenceSettingsScreen extends StatelessWidget {
  const IntelligenceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return PlanningScaffold(
      title: context.t('إعدادات الذكاء'),
      body: ServerView<(Json, Json?, Json?, Json)>(
        load: () async {
          final bundle = DefaultAssetBundle.of(context);
          final rules = jsonDecode(await bundle.loadString('assets/intel_rules.json')) as Json;
          final center = await repo.commandCenter();
          Json? prefs;
          try {
            prefs = await repo.notificationPreferences();
          } catch (_) {}
          return (center, prefs, await repo.aiStatus(), rules);
        },
        builder: (context, data, _) {
          final (center, prefs, ai, rules) = data;
          final p = context.palette;
          final market = center.objOr('market');
          final portfolios = [for (final e in (center['portfolios'] as List? ?? const [])) e as Json];
          final ind = rules.objOr('INDICATOR_SETTINGS');
          int n(Json j, String a, String b) => (j.objOr(a)[b] as num).toInt();
          num v(Json j, String a, String b) => j.objOr(a)[b] as num;
          final aging = rules.objOr('PRICE_AGING_AFTER_DAYS');
          final active = market.text('state') == 'active';
          final dataType = market['dataType'] as String?;
          final lastRun = market['lastRun'] is Map ? DateTime.tryParse((market['lastRun'] as Json).text('finishedAt'))?.toLocal() : null;
          String unread(String s) => context.t(s);
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(context.t('هذه الصفحة للعرض فقط: تجمع الإعدادات الموجودة التي تعتمد عليها صفحات ذكاء الاستثمار، ومكان تغيير كل منها. لا يُحفظ هنا أي شيء.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted)),
            const SizedBox(height: 12),
            _Section(title: context.t('مصدر الأسعار وحداثتها'), where: context.t('مزود الأسعار يُفعَّل على الخادم بعد التحقق من ترخيصه، وقواعد الحداثة ثابتة في التطبيق.'), rows: [
              (
                context.t('مصدر الأسعار'),
                active
                    ? '${market['providerName'] ?? market['provider'] ?? ''}${dataType == null ? '' : ' · ${context.t((rules.objOr('QUOTE_DATA_TYPE_LABELS')[dataType] as String?) ?? dataType)}'}'
                    : context.t('يدوي: لا يوجد مزود أسعار مفعّل'),
                null,
              ),
              if (active && lastRun != null) (context.t('آخر تحديث من المزود'), sinceLabel(context, lastRun), null),
              (context.t('متى يظهر السعر «لحظيًا»'), context.t('سعر لحظي من مزود مرخص وصل خلال {0} دقيقة فقط', [rules['LIVE_QUOTE_MAX_MINUTES'] as num]), null),
              (context.t('متى يبدأ السعر في التقادم'), context.t('اليدوي بعد {0} أيام · المزود بعد {1} يوم', [aging['manual'] as num, aging['provider'] as num]), null),
              (context.t('متى يصبح السعر «قديمًا»'), context.t('اليدوي بعد {0} يومًا · المزود بعد {1} أيام', [rules['MANUAL_PRICE_STALE_DAYS'] as num, rules['PROVIDER_QUOTE_STALE_DAYS'] as num]), null),
            ]),
            _Section(title: context.t('المؤشرات الفنية'), where: context.t('قيم ثابتة في التطبيق؛ تعديلها مخطط لاحقًا.'), rows: [
              (context.t('القوة النسبية RSI'), context.t('الفترة {0} · مرتفع من {1} · منخفض حتى {2}', [n(ind, 'rsi', 'period'), n(ind, 'rsi', 'high'), n(ind, 'rsi', 'low')]), null),
              ('MACD', '${n(ind, 'macd', 'fast')} / ${n(ind, 'macd', 'slow')} / ${n(ind, 'macd', 'signal')}', null),
              (context.t('المتوسطان البسيطان'), context.t('{0} و{1} سعرًا', [n(ind, 'sma', 'short'), n(ind, 'sma', 'long')]), null),
              ('MFI', context.t('الفترة {0}', [n(ind, 'mfi', 'period')]), null),
              (context.t('طفرة الحجم'), context.t('حجم اليوم {0} أضعاف متوسط {1} يومًا أو أكثر', [v(ind, 'volumeSpike', 'ratio'), n(ind, 'volumeSpike', 'period')]), null),
              (context.t('الدعم والمقاومة'), context.t('يلزم {0} سعرًا · تُجمع المستويات ضمن {1}%', [n(ind, 'levels', 'needed'), v(ind, 'levels', 'tolerancePercent')]), null),
              (context.t('تباعد الأسعار'), context.t('وسيط الفجوة بين الأسعار {0} أيام أو أقل، وإلا لا يُحسب مؤشر يومي', [rules['MAX_MEDIAN_GAP_DAYS'] as num]), null),
            ]),
            _Section(title: context.t('حدود التركّز لكل محفظة استثمارية'), where: context.t('تُغيَّر من صفحة كل محفظة استثمارية، في قسم التوزيع والتركّز.'), rows: [
              if (portfolios.isEmpty) (context.t('لا توجد محافظ استثمارية بعد'), '—', null),
              for (final pf in portfolios)
                (
                  pf.text('name'),
                  context.t('السهم: تنبيه {0}% · مرتفع {1}% · القطاع: تنبيه {2}%', [pf.objOr('limits')['stockWarning'] ?? '—', pf.objOr('limits')['stockHigh'] ?? '—', pf.objOr('limits')['sectorWarning'] ?? '—']),
                  (context.t('فتح صفحة المحفظة الاستثمارية'), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PortfolioScreen(id: pf.intOr('portfolioId'))))),
                ),
            ]),
            _Section(title: context.t('التنبيهات والإشعارات'), where: context.t('تنبيهات الأسعار تُفحص عند تسجيل سعر جديد وبعد تحديث المزود اليومي. ليست لحظية، ولا تنفذ أي أمر بيع أو شراء.'), rows: [
              (
                context.t('الإشعارات المالية داخل التطبيق'),
                prefs == null ? unread('تعذرت القراءة') : context.t(prefs.flag('inAppFinancial') ? 'مفعّلة' : 'متوقفة: لن تصلك تنبيهات الأسعار'),
                (context.t('إعدادات الإشعارات'), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationSettingsScreen()))),
              ),
              for (final pf in portfolios) (context.t('تنبيهات أسعار: {0}', [pf.text('name')]), context.t('{0} قيد الانتظار · {1} تحقق', [pf.objOr('alerts').intOr('pending'), pf.objOr('alerts').intOr('triggered')]), null),
            ]),
            _Section(title: context.t('الذكاء الاصطناعي'), where: context.t('مساعد الاستثمار الذكي لم يُبنَ بعد. هذه حالة المساعد الذكي الحالي.'), rows: [
              (
                context.t('المساعد الذكي'),
                ai == null
                    ? unread('تعذرت القراءة')
                    : context.t(!ai.flag('available') ? 'غير متاح على هذا الخادم' : (ai.flag('consented') ? 'متاح، ووافقت على استخدامه' : 'متاح، ولم توافق على استخدامه بعد')),
                (context.t('فتح المساعد الذكي'), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AiScreen()))),
              ),
            ]),
            _Section(title: context.t('نقاط الخبرة'), where: context.t('تُمنح النقاط لأفعال مقصودة محددة فقط، مع منع التكرار وحد يومي.'), rows: [
              (context.t('صفحات ذكاء الاستثمار'), context.t('فتحها وعرض الأسهم وتحديث الأسعار والتحليل الآلي لا تمنح نقاطًا'), null),
            ]),
          ]);
        },
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.where, required this.rows});

  final String title;
  final String where;

  /// Label, value, an optional link (its label and what it opens).
  final List<(String, String, (String, VoidCallback)?)> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
          const SizedBox(height: 2),
          Text(where, style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)),
          for (final (label, value, link) in rows) ...[
            Divider(height: 18, color: p.divider),
            Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted)),
            if (link != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)), onPressed: link.$2, child: Text(link.$1)),
              ),
          ],
        ]),
      ),
    );
  }
}
