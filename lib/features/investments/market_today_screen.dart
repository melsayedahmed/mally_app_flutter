import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/investments/investments_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../planning/common.dart';
import '../wealth/kit.dart';
import 'investments_screens.dart' show qty;
import 'market_labels.dart';

/// «السوق اليوم» (web /investments/market): every listed EGX stock — what it was, what it is now and the change —
/// and the main indices. Prices arrive automatically about every 15 minutes during the session; the source is named.
class MarketTodayScreen extends StatefulWidget {
  const MarketTodayScreen({super.key});

  @override
  State<MarketTodayScreen> createState() => _MarketTodayScreenState();
}

class _MarketTodayScreenState extends State<MarketTodayScreen> {
  final _search = TextEditingController();
  String _filter = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static int _direction(MarketStock s) => s.changePercent == null ? 0 : (double.tryParse(s.changePercent!) ?? 0).sign.toInt();

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('السوق اليوم'),
      body: ServerView<MarketToday>(
        load: repos.investments.marketToday,
        builder: (context, m, _) {
          final p = context.palette;
          if (m.stocks.isEmpty) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              EmptyCard(icon: LucideIcons.activity, title: context.t('لسه مفيش أسعار للسوق'), text: context.t('الأسعار بتتجاب تلقائياً كل 15 دقيقة أثناء الجلسة (الأحد للخميس) وبعد الإغلاق — هتظهر هنا بعد أول تحديث.')),
            ]);
          }
          final needle = _search.text.trim().toLowerCase();
          final rows = [
            for (final s in m.stocks)
              if ((needle.isEmpty || '${s.symbol} ${s.nameAr ?? ''} ${s.nameEn ?? ''}'.toLowerCase().contains(needle)) &&
                  (_filter == 'all' || (_filter == 'held' ? s.held : _filter == 'up' ? _direction(s) > 0 : _direction(s) < 0)))
                s,
          ]..sort((a, b) => (double.tryParse(b.changePercent ?? '') ?? -1e9).compareTo(double.tryParse(a.changePercent ?? '') ?? -1e9));
          final up = m.stocks.where((s) => _direction(s) > 0).length;
          final down = m.stocks.where((s) => _direction(s) < 0).length;
          String when(DateTime date, String? time) {
            final day = DateTime(date.year, date.month, date.day);
            final now = DateTime.now();
            final isToday = day == DateTime(now.year, now.month, now.day);
            if (isToday) return time ?? context.t('إغلاق');
            return time == null ? context.t('إغلاق {0}', [context.shortDate(date)]) : '${context.shortDate(date)} $time';
          }

          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            Text(context.t('كل الأسهم المقيدة في البورصة المصرية: كان بكام، بقى بكام، وطلع أو نزل كام في المية.'), style: TextStyle(fontSize: 13, color: p.textMuted)),
            if (m.source != null && m.fetchedAt != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(context.t('المصدر: {0} · متأخر حوالي {1} دقيقة · آخر تحديث {2}', [m.source!, '${m.delayMinutes}', context.timestamp(m.fetchedAt!)]), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
              ),
            if (m.indices.isNotEmpty) ...[
              PageHeading(context.t('المؤشرات')),
              FigureCard(children: [
                for (final i in m.indices)
                  FigureRow(
                    label: i.name,
                    hint: when(i.date, i.time),
                    value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(qty(i.price), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
                      PercentText(i.changePercent, style: const TextStyle(fontSize: 11.5)),
                    ]),
                  ),
              ]),
            ],
            PageHeading(context.t('الأسهم ({0})', ['${m.stocks.length}'])),
            Text(context.t('{0} طالع · {1} نازل · {2} ثابت', ['$up', '$down', '${m.stocks.length - up - down}']), style: TextStyle(fontSize: 12, color: p.textMuted)),
            const SizedBox(height: 8),
            MallyTextField(label: context.t('بحث'), controller: _search, hint: context.t('اسم السهم أو رمزه'), icon: LucideIcons.search, onChanged: (_) => setState(() {})),
            const SizedBox(height: 8),
            ChoiceGroup(label: context.t('عرض'), children: [
              for (final f in const [('all', 'الكل'), ('up', 'طالعة'), ('down', 'نازلة'), ('held', 'في محافظي')]) ChoicePill(label: context.t(f.$2), selected: _filter == f.$1, onTap: () => setState(() => _filter = f.$1)),
            ]),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(context.t('مفيش أسهم مطابقة'), textAlign: TextAlign.center, style: TextStyle(color: p.textMuted)))
            else
              FigureCard(children: [
                for (final s in rows)
                  FigureRow(
                    label: '${s.symbol} · ${s.name}',
                    hint: [
                      if (s.held) context.t('في محافظك'),
                      ?(industryLabel(context, s.industry) ?? sectorLabel(context, s.sector)),
                      if (s.previousClose != null) context.t('كان {0}', [qty(s.previousClose)]),
                      when(s.date, s.time),
                    ].join(' · '),
                    value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(qty(s.price), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
                      PercentText(s.changePercent, style: const TextStyle(fontSize: 11.5)),
                    ]),
                  ),
              ]),
            FootNote(context.t('الأسعار للمتابعة بس ومتأخرة حوالي 15 دقيقة عن السوق — مش للتداول اللحظي. «كان» هو إغلاق الجلسة اللي قبلها، والحجم بيظهر بعد الإغلاق. الأسماء والقطاعات من المصدر، وسجل آخر 6 شهور من stockanalysis.com.')),
          ]);
        },
      ),
    );
  }
}
