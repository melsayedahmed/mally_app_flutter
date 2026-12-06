import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/investments/advanced_investments_repository.dart';
import '../../data/server_repo.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../parity/parity_kit.dart';
import '../payday/payday_forms.dart' show OptionalDateChoice, PickDate;
import '../planning/common.dart';
import '../wealth/kit.dart';
import 'strategy_lab_screens.dart';
import 'subscriptions_screens.dart';

Money _m(Json j, String k) => Money.parse(j.text(k, '0'));
String _l(BuildContext c, String table, String? key) => c.t(InvestLabels.of(table, key));
String _pct(Object? v) => v == null ? '—' : '$v%';

Future<T> _withLabels<T>(Future<T> Function() load) async {
  await InvestLabels.load();
  return load();
}

// ---------------------------------------------------------------- reports

/// «تقارير الاستثمار» (web InvestmentReportsPage): the year — realized
/// profit, dividends, costs and taxes, capital in and out, by stock and by
/// month. Realized and unrealized are never mixed; dividends are counted once.
class AnnualReportScreen extends StatefulWidget {
  const AnnualReportScreen({super.key});

  @override
  State<AnnualReportScreen> createState() => _AnnualReportScreenState();
}

class _AnnualReportScreenState extends State<AnnualReportScreen> {
  int _year = DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('تقارير الاستثمار'),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: PeriodStepper(label: '$_year', canNext: _year < DateTime.now().year, onStep: (d) => setState(() => _year += d))),
        Expanded(
          child: ServerView<Json>(
            reloadKey: _year,
            load: () => repo.annualReport(_year),
            builder: (context, d, _) {
              final p = context.palette;
              final r = d.objOr('realized');
              final dv = d.objOr('dividends');
              final c = d.objOr('costs');
              final cap = d.objOr('capital');
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                if (d.flag('partial')) Text(context.t('السنة لم تنتهِ: حتى {0}', [context.longDate(parseDay(d.text('to')))]), style: TextStyle(fontSize: 12, color: p.textMuted)),
                const SizedBox(height: 6),
                HeroSurface(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(context.t('صافي النتيجة'), style: TextStyle(color: p.textMuted)), SignedMoney(_m(d, 'netResult'), signed: true, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900))])),
                PageHeading(context.t('الربح المحقق من البيع')),
                FigureCard(children: [
                  FigureRow(label: context.t('عدد عمليات البيع'), value: Text(context.count(r.intOr('sales')))),
                  FigureRow(label: context.t('المتحصلات'), value: SignedMoney(_m(r, 'proceeds'))),
                  FigureRow(label: context.t('تكلفة المباع'), value: SignedMoney(_m(r, 'costOfSold'))),
                  FigureRow(label: context.t('الأرباح'), value: SignedMoney(_m(r, 'gains'))),
                  FigureRow(label: context.t('الخسائر'), value: SignedMoney(-_m(r, 'losses'))),
                  FigureRow(label: context.t('الصافي'), strong: true, value: SignedMoney(_m(r, 'net'), signed: true)),
                ]),
                PageHeading(context.t('التوزيعات')),
                FigureCard(children: [
                  FigureRow(label: context.t('الإجمالي'), hint: context.t('{0} توزيع', [dv.intOr('count')]), value: SignedMoney(_m(dv, 'gross'))),
                  FigureRow(label: context.t('رسوم وضرائب'), value: SignedMoney(-(_m(dv, 'fees') + _m(dv, 'taxes')))),
                  FigureRow(label: context.t('الصافي'), strong: true, value: SignedMoney(_m(dv, 'net'))),
                ]),
                PageHeading(context.t('التكاليف')),
                FigureCard(children: [
                  FigureRow(label: context.t('عمولات التداول'), value: SignedMoney(_m(c, 'tradeFees'))),
                  FigureRow(label: context.t('ضرائب التداول'), value: SignedMoney(_m(c, 'tradeTaxes'))),
                  FigureRow(label: context.t('رسوم وضرائب أخرى'), value: SignedMoney(_m(c, 'otherFees') + _m(c, 'otherTaxes'))),
                  FigureRow(label: context.t('اشتراكات المنصات'), value: SignedMoney(_m(c, 'platformSubscriptions'))),
                  FigureRow(label: context.t('الإجمالي'), strong: true, value: SignedMoney(_m(c, 'total'))),
                ]),
                PageHeading(context.t('رأس المال')),
                FigureCard(children: [
                  FigureRow(label: context.t('الإيداعات'), value: SignedMoney(_m(cap, 'deposits'))),
                  FigureRow(label: context.t('السحوبات'), value: SignedMoney(_m(cap, 'withdrawals'))),
                  FigureRow(label: context.t('الصافي'), value: SignedMoney(_m(cap, 'net'))),
                ]),
                if (d.list('stocks').isNotEmpty) ...[
                  PageHeading(context.t('حسب السهم')),
                  FigureCard(children: [
                    for (final s in d.list('stocks')) FigureRow(label: '${s.text('name')} · ${s.text('symbol')}', hint: context.t('توزيعات {0}', [moneyLabel(context, _m(s, 'dividendsNet'))]), value: SignedMoney(_m(s, 'realized'), signed: true)),
                  ]),
                ],
                if (d.list('byMonth').isNotEmpty) ...[
                  PageHeading(context.t('حسب الشهر')),
                  FigureCard(children: [
                    for (final m in d.list('byMonth'))
                      FigureRow(label: context.monthLabel(int.parse(m.text('month').substring(0, 4)), int.parse(m.text('month').substring(5, 7))), hint: context.t('توزيعات {0} · تكاليف {1}', [moneyLabel(context, _m(m, 'dividends')), moneyLabel(context, _m(m, 'costs'))]), value: SignedMoney(_m(m, 'realized'), signed: true)),
                  ]),
                ],
                FootNote(context.t('الأرباح غير المحققة لا تدخل في التقرير السنوي؛ تظهر في صفحة كل محفظة.')),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

/// A portfolio's performance (web performance report): time-weighted and
/// money-weighted return, capital, results by kind, fees, against benchmarks.
class PerformanceScreen extends StatelessWidget {
  const PerformanceScreen({super.key, required this.portfolioId, required this.name});

  final int portfolioId;
  final String name;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('أداء {0}', [name]),
      body: ServerView<Json>(
        load: () => _withLabels(() => repo.performance(portfolioId)),
        builder: (context, d, _) {
          final twr = d.objOr('twr');
          final mwr = d.objOr('mwr');
          final cap = d.objOr('capital');
          final fees = d.objOr('fees');
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            StatGrid(children: [
              StatTile(label: context.t('العائد الموزون بالزمن'), hint: twr['annual'] == null ? null : context.t('سنوي {0}', [_pct(twr['annual'])]), child: PercentText(twr.str('percent'))),
              StatTile(label: context.t('العائد الموزون بالمبالغ'), hint: mwr['annual'] == null ? null : context.t('سنوي {0}', [_pct(mwr['annual'])]), child: PercentText(mwr.str('period'))),
            ]),
            PageHeading(context.t('رأس المال والنتيجة')),
            FigureCard(children: [
              FigureRow(label: context.t('القيمة في البداية'), value: SignedMoney(_m(cap, 'startValue'))),
              FigureRow(label: context.t('الإيداعات'), value: SignedMoney(_m(cap, 'deposits'))),
              FigureRow(label: context.t('السحوبات'), value: SignedMoney(_m(cap, 'withdrawals'))),
              FigureRow(label: context.t('القيمة الآن'), value: SignedMoney(_m(cap, 'endValue'))),
              FigureRow(label: context.t('المكسب'), strong: true, value: SignedMoney(_m(cap, 'gain'), signed: true)),
              FigureRow(label: context.t('منه محقق'), value: SignedMoney(_m(cap, 'realized'), signed: true)),
              FigureRow(label: context.t('منه غير محقق'), value: SignedMoney(_m(cap, 'unrealized'), signed: true)),
              FigureRow(label: context.t('منه توزيعات'), value: SignedMoney(_m(cap, 'dividends'))),
              FigureRow(label: context.t('تكاليف التداول'), value: SignedMoney(-_m(cap, 'tradeCosts'))),
            ]),
            PageHeading(context.t('التكاليف')),
            FigureCard(children: [
              FigureRow(label: context.t('إجمالي التكاليف'), value: SignedMoney(_m(fees, 'total'))),
              FigureRow(label: context.t('أثر التكاليف على العائد'), value: Text(_pct(fees['dragPercent']))),
              FigureRow(label: context.t('معدل الدوران'), value: Text(_pct(fees['turnoverPercent']))),
            ]),
            PageHeading(context.t('مقارنة بالمؤشرات')),
            FigureCard(children: [
              for (final b in d.list('benchmarks'))
                FigureRow(
                  label: b.text('label'),
                  value: b.objOr('result').flag('available') ? PercentText(b.objOr('result').str('percent')) : Text(context.t(InvestLabels.of('', b.objOr('result').text('reason'))), style: TextStyle(fontSize: 12, color: context.palette.textFaint)),
                ),
            ]),
            FootNote(context.t('العائد محسوب من قيمك المسجلة؛ الأداء السابق لا يضمن نتائج مستقبلية.')),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- rewards

class InvestRewardsScreen extends StatefulWidget {
  const InvestRewardsScreen({super.key});

  @override
  State<InvestRewardsScreen> createState() => _InvestRewardsScreenState();
}

class _InvestRewardsScreenState extends State<InvestRewardsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('مكافآت الاستثمار'),
      body: ServerView<Json>(
        load: () => _withLabels(repo.rewards),
        builder: (context, d, _) {
          final p = context.palette;
          final s = d.objOr('summary');
          final next = s['next'] as Json?;
          Widget item(String title, String description, int points, String status, {String? progress}) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassSurface(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Icon(status == 'completed' || status == 'earned' ? LucideIcons.circleCheck : LucideIcons.circle, size: 18, color: status == 'completed' || status == 'earned' ? p.income : p.textFaint),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(context.t(title), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
                        Text(context.t(description), style: TextStyle(fontSize: 12, color: p.textMuted)),
                        if (progress != null) Text(progress, style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                      ]),
                    ),
                    Text('+$points', style: TextStyle(fontWeight: FontWeight.w800, color: p.income)),
                  ]),
                ),
              );
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            StatGrid(children: [
              StatTile(label: context.t('نقاطك'), hint: context.t('هذا الشهر {0}', [s.intOr('pointsThisMonth')]), child: Text(context.count(s.intOr('totalPoints')))),
              StatTile(label: context.t('المهام'), child: Text('${s.intOr('tasksCompleted')} / ${s.intOr('tasksAvailable')}')),
              StatTile(label: context.t('الإنجازات'), child: Text('${s.intOr('achievementsEarned')} / ${s.intOr('achievementsTotal')}')),
              StatTile(label: context.t('تحديات نشطة'), child: Text(context.count(s.intOr('activeChallenges')))),
            ]),
            if (next != null) Padding(padding: const EdgeInsets.only(top: 8), child: InfoCard(text: context.t('التالي: {0} ({1} من {2})', [context.t(next.text('title')), next.intOr('current'), next.intOr('target')]), icon: LucideIcons.flag, tone: p.brandText)),
            const SizedBox(height: 10),
            Segmented<int>(options: [(0, context.t('المهام')), (1, context.t('التحديات')), (2, context.t('الإنجازات'))], value: _tab, onChanged: (v) => setState(() => _tab = v)),
            const SizedBox(height: 10),
            if (_tab == 0) for (final t in d.list('tasks')) item(t.text('title'), t.text('description'), t.intOr('points'), t.text('status')),
            if (_tab == 1)
              for (final c in d.list('challenges')) item(c.text('title'), c.text('description'), c.intOr('points'), c.text('status'), progress: '${c.intOr('progress')} / ${c.intOr('target')} · ${_l(context, 'STOCK_CHALLENGE_CADENCE_LABELS', c.str('cadence'))}'),
            if (_tab == 2) for (final a in d.list('achievements')) item(a.text('title'), a.text('description'), a.intOr('points'), a.flag('earned') ? 'earned' : 'open', progress: context.t(a.text('how'))),
            FootNote(context.t('النقاط على استخدامك المنظم للأدوات — لا علاقة لها بربح أو خسارة.')),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- IPOs & rights

/// «الاكتتابات» (web InvestmentSubscriptionsPage): what you paid, got back
/// and were allocated, the offerings you follow (and the calendar's), and
/// rights; your applications (each one's payment, allocation and refund).
class OfferingsScreen extends StatelessWidget {
  const OfferingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('الاكتتابات'),
      actions: [IconButton(tooltip: context.t('طرح جديد'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, const OfferingFormScreen()))],
      body: ServerView<(Json, List<Json>)>(
        load: () => _withLabels(() async => (await repo.subscriptionsOverview(), await repo.offerings())),
        builder: (context, d, _) {
          final p = context.palette;
          final (o, list) = d;
          final a = o.objOr('actual');
          final pend = o.objOr('pending');
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            StatGrid(children: [
              StatTile(label: context.t('طلبات الاكتتاب'), child: Text(context.count(a.intOr('applications')))),
              StatTile(label: context.t('المدفوع'), child: SignedMoney(_m(a, 'paid'))),
              StatTile(label: context.t('المسترد'), child: SignedMoney(_m(a, 'refundsReceived'))),
              StatTile(label: context.t('محجوز حالياً'), child: SignedMoney(_m(pend, 'held'))),
              StatTile(label: context.t('أسهم مخصصة'), child: Text(a.text('allocatedShares', '0'))),
              StatTile(label: context.t('استردادات منتظرة'), child: SignedMoney(_m(pend, 'refundsPending'))),
            ]),
            if (o.list('applications').isNotEmpty) ...[
              PageHeading(context.t('طلباتي')),
              FigureCard(children: [for (final a in o.list('applications')) ApplicationRow(a: a)]),
            ],
            PageHeading(context.t('الطروحات')),
            if (list.isEmpty)
              EmptyCard(icon: LucideIcons.badgePercent, title: context.t('لا توجد طروحات'), text: context.t('تابع طرحاً من تقويم الطروحات، أو أضف طرحاً من إعلانه الرسمي.'), action: PrimaryButton(label: context.t('طرح جديد'), icon: LucideIcons.plus, onPressed: () => openForm(context, const OfferingFormScreen())))
            else
              for (final x in list) ...[
                GlassSurface(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text('${x.text('companyName')}${x['symbol'] != null ? ' · ${x.text('symbol')}' : ''}', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong))),
                      ToneBadge(label: _l(context, 'OFFERING_STATE_LABELS', x.text('state')), tone: Tone.brand),
                    ]),
                    Text(
                      [_l(context, 'OFFERING_TYPE_LABELS', x.text('offeringType')), x.text('exchange'), if (x['offerPrice'] != null) context.t('سعر الطرح {0}', [x.text('offerPrice')]), if (x['subscriptionEnd'] != null) context.t('ينتهي {0}', [context.longDate(parseDay(x.text('subscriptionEnd')))])].join(' · '),
                      style: TextStyle(fontSize: 12, color: p.textMuted),
                    ),
                    Text(_l(context, 'OFFERING_VERIFICATION_LABELS', x.text('verification')), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: x['offeringId'] != null
                          ? TextButton(onPressed: () => pushPage(context, OfferingScreen(id: x.intOr('offeringId'))), child: Text(context.t('التفاصيل')))
                          : TextButton(onPressed: () => runAction(context, () => repo.followCatalog(x.intOr('catalogId')), 'تمت متابعة الطرح'), child: Text(context.t('متابعة الطرح'))),
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
              ],
            FootNote(context.t('لا نضيف طروحات أو مواعيد أو أسعاراً من عندنا: ما تراه هو الإعلان الرسمي كما أُدخل (التقويم الرسمي) أو كما أدخلته أنت.{0}', [''])),
          ]);
        },
      ),
    );
  }
}

class OfferingScreen extends StatelessWidget {
  const OfferingScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('الطرح'),
      body: ServerView<Json>(
        load: () => _withLabels(() => repo.offering(id)),
        builder: (context, d, _) {
          final p = context.palette;
          final o = d.objOr('offering');
          String? day(String k) => o[k] == null ? null : context.longDate(parseDay(o.text(k)));
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            Row(children: [
              Expanded(child: Text(o.text('companyName'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'edit') return openForm(context, OfferingFormScreen(offering: o));
                  if (v == 'phase') return openForm(context, OfferingPhaseScreen(offering: o));
                  if (!await confirmAction(context, title: context.t('حذف الطرح'), message: o.text('companyName'), confirmLabel: context.t('حذف'))) return;
                  if (context.mounted && await runAction(context, () => repo.deleteOffering(id), 'تم الحذف') && context.mounted) Navigator.of(context).pop();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
                  PopupMenuItem(value: 'phase', child: Text(context.t('المرحلة'))),
                  if (d.list('applications').isEmpty && d.list('rights').isEmpty) PopupMenuItem(value: 'delete', child: Text(context.t('حذف'))),
                ],
              ),
            ]),
            Text('${_l(context, 'OFFERING_TYPE_LABELS', o.text('offeringType'))} · ${_l(context, 'OFFERING_STATE_LABELS', d.text('state'))} · ${_l(context, 'OFFERING_VERIFICATION_LABELS', o.text('verification'))}', style: TextStyle(color: p.textMuted)),
            if (o['phase'] == 'cancelled' && o['cancelReason'] != null) Text(context.t('ملغى: {0}', [o.text('cancelReason')]), style: TextStyle(color: p.expense)),
            if (d.text('state') != 'cancelled') ...[
              const SizedBox(height: 10),
              PrimaryButton(label: context.t('طلب اكتتاب'), icon: LucideIcons.plus, onPressed: () => openForm(context, ApplicationFormScreen(offeringId: id))),
            ],
            PageHeading(context.t('المواعيد والشروط')),
            FigureCard(children: [
              for (final e in {
                'الإعلان': day('announcementDate'),
                'بداية الاكتتاب': day('subscriptionStart'),
                'نهاية الاكتتاب': day('subscriptionEnd'),
                'آخر موعد للدفع': day('paymentDeadline'),
                'التخصيص المتوقع': day('expectedAllocationDate'),
                'القيد المتوقع': day('expectedListingDate'),
                'سعر الطرح': o.str('offerPrice'),
                'الحد الأدنى': o.str('minQuantity'),
                'الحد الأقصى': o.str('maxQuantity'),
              }.entries)
                if (e.value != null) FigureRow(label: context.t(e.key), value: Text(e.value!)),
            ]),
            PageHeading(context.t('طلباتك لهذا الطرح')),
            if (d.list('applications').isEmpty)
              Text(context.t('سجّل طلبك بعد تقديمه لدى شركة السمسرة أو البنك.'), style: TextStyle(color: p.textMuted))
            else
              FigureCard(children: [for (final a in d.list('applications')) ApplicationRow(a: a, showCompany: false)]),
            if (o['offeringType'] == 'rights') ...[
              PageHeading(context.t('الأحقية')),
              Text(context.t('من رصيدك المسجل في نهاية يوم الاستحقاق (اليوم السابق لتاريخ Ex-date، أو تاريخ القيد). «نظري» حتى تؤكده من كشف السمسار.'), style: TextStyle(fontSize: 12, color: p.textMuted)),
              const SizedBox(height: 6),
              if (o['symbol'] == null)
                Text(context.t('أضف رمز الشركة إلى الطرح لنطابقه مع أسهمك.'), style: TextStyle(color: p.textMuted))
              else if (d.list('eligibility').isEmpty)
                Text(context.t('لا يوجد سهم برمز {0} في محافظك النشطة — لا أحقية مسجلة.', [o.text('symbol')]), style: TextStyle(color: p.textMuted))
              else
                for (final e in d.list('eligibility'))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassSurface(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Expanded(child: Text('${e.text('assetName')} · ${e.text('portfolioName')}', style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
                          ToneBadge(label: _l(context, 'ELIGIBILITY_STATUS_LABELS', e.text('status')), tone: Tone.neutral),
                        ]),
                        if (e['result'] is Json) ...[
                          FigureRow(label: context.t('رصيدك في {0}', [e['entitlementDate'] == null ? '—' : context.longDate(parseDay(e.text('entitlementDate')))]), value: Text(context.t('{0} سهم', [q4(e.objOr('result')['held'])]))),
                          FigureRow(label: context.t('الأحقية النظرية'), value: Text(context.t('{0} سهم', [q4(e.objOr('result')['entitled'])]))),
                          FigureRow(label: context.t('كسور لا تُستحق'), value: Text(q4(e.objOr('result')['fraction']))),
                          FigureRow(label: context.t('أقصى مبلغ اكتتاب'), value: e.objOr('result')['maxAmount'] == null ? const Text('—') : SignedMoney(_m(e.objOr('result'), 'maxAmount'))),
                        ],
                        if (e['reason'] != null) Text(context.t(e.text('reason')), style: TextStyle(fontSize: 12, color: p.warning)),
                        if (e['actionId'] != null)
                          Text(context.t('حقك مسجل — انظر «حقوقك في هذا الطرح» أدناه.'), style: TextStyle(fontSize: 12, color: p.income))
                        else
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton(
                              onPressed: o['ratioNew'] == null || o['offerPrice'] == null ? null : () => openForm(context, EntitlementFormScreen(offeringId: id, row: e)),
                              child: Text(context.t('تسجيل الأحقية')),
                            ),
                          ),
                      ]),
                    ),
                  ),
            ],
            if (d.list('rights').isNotEmpty) ...[
              PageHeading(context.t('حقوقك في هذا الطرح')),
              for (final v in d.list('rights')) RightsPositionCard(v: v),
            ],
            if (o['prospectusUrl'] != null) TextButton.icon(onPressed: () => openExternal(context, o.text('prospectusUrl')), icon: const Icon(LucideIcons.externalLink, size: 16), label: Text(context.t('نشرة الاكتتاب'))),
          ]);
        },
      ),
    );
  }
}

class OfferingFormScreen extends StatefulWidget {
  const OfferingFormScreen({super.key, this.offering});

  final Json? offering;

  @override
  State<OfferingFormScreen> createState() => _OfferingFormScreenState();
}

class _OfferingFormScreenState extends State<OfferingFormScreen> with FormStateKit {
  late final Json? _o = widget.offering;
  late String _type = _o?.text('offeringType') ?? 'ipo';
  late final _company = TextEditingController(text: _o?.text('companyName') ?? '');
  late final _symbol = TextEditingController(text: _o?.str('symbol') ?? '');
  late final _price = TextEditingController(text: _o?.str('offerPrice') ?? '');
  late final _min = TextEditingController(text: _o?.str('minQuantity') ?? '');
  late final _max = TextEditingController(text: _o?.str('maxQuantity') ?? '');
  late final _url = TextEditingController(text: _o?.str('prospectusUrl') ?? '');
  late DateTime? _start = _o?['subscriptionStart'] == null ? null : parseDay(_o!.text('subscriptionStart'));
  late DateTime? _end = _o?['subscriptionEnd'] == null ? null : parseDay(_o!.text('subscriptionEnd'));

  @override
  void initState() {
    super.initState();
    InvestLabels.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    for (final c in [_company, _symbol, _price, _min, _max, _url]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_o == null ? 'طرح جديد' : 'تعديل الطرح'),
        saveLabel: context.t(_o == null ? 'إضافة' : 'حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_company.text.trim().isEmpty) 'companyName': 'هذا الحقل مطلوب'})) return;
          String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
          final body = <String, Object?>{
            if (_o != null) ...{for (final k in _o.keys) if (!const {'id', 'createdAt', 'updatedAt', 'phase', 'cancelReason', 'catalogId', 'userId'}.contains(k)) k: _o[k]},
            'offeringType': _type,
            'exchange': _o?.text('exchange') ?? 'EGX',
            'companyName': _company.text.trim(),
            'symbol': opt(_symbol),
            'offerPrice': opt(_price),
            'minQuantity': opt(_min),
            'maxQuantity': opt(_max),
            'prospectusUrl': opt(_url),
            'subscriptionStart': _start == null ? null : isoDay(_start!),
            'subscriptionEnd': _end == null ? null : isoDay(_end!),
          };
          submit(() => Repos.of(context).parity.invest.saveOffering(_o?.intOr('id'), body), 'تم الحفظ');
        },
        children: [
          ChoiceGroup(label: context.t('نوع الطرح'), error: err('offeringType'), children: [
            for (final t in const ['ipo', 'follow_on', 'rights']) ChoicePill(label: _l(context, 'OFFERING_TYPE_LABELS', t), selected: _type == t, onTap: () => setState(() => (_type = t, dirty = true))),
          ]),
          FormSection(child: MallyTextField(label: context.t('اسم الشركة'), controller: _company, maxLength: 160, error: err('companyName'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('الرمز (اختياري)'), controller: _symbol, ltr: true, error: err('symbol'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('سعر الطرح (اختياري)'), controller: _price, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('offerPrice'), onChanged: (_) => touch())),
          FormSection(child: OptionalDateChoice(label: context.t('بداية الاكتتاب'), value: _start, error: err('subscriptionStart'), onChanged: (d) => setState(() => (_start = d, dirty = true)))),
          FormSection(child: OptionalDateChoice(label: context.t('نهاية الاكتتاب'), value: _end, error: err('subscriptionEnd'), onChanged: (d) => setState(() => (_end = d, dirty = true)))),
          FormSection(child: MallyTextField(label: context.t('الحد الأدنى للكمية (اختياري)'), controller: _min, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('minQuantity'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('الحد الأقصى للكمية (اختياري)'), controller: _max, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('maxQuantity'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('رابط نشرة الاكتتاب (اختياري)'), controller: _url, ltr: true, hint: 'https://', error: err('prospectusUrl'), onChanged: (_) => touch())),
          FormSection(child: Notice(text: context.t('أدخل البيانات كما في الإعلان الرسمي؛ يبقى الطرح «غير موثّق» حتى تتحقق منه.'))),
        ],
      );
}

class RightsScreen extends StatelessWidget {
  const RightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('حقوق الاكتتاب'),
      body: ServerView<(Json, List<Json>)>(
        load: () => _withLabels(() async => (await repo.subscriptionsOverview(), await repo.rights())),
        builder: (context, d, _) {
          final (o, list) = d;
          final r = o.objOr('rights');
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            StatGrid(children: [
              StatTile(label: context.t('حقوق نشطة'), child: Text(context.count(r.intOr('active')))),
              StatTile(label: context.t('المستحق'), child: Text(r.text('entitled', '0'))),
              StatTile(label: context.t('المُكتتب به'), child: Text(r.text('exercised', '0'))),
              StatTile(label: context.t('المباع'), hint: context.t('متحصلات {0}', [moneyLabel(context, _m(r, 'saleProceeds'))]), child: Text(r.text('sold', '0'))),
              StatTile(label: context.t('المنتهي'), child: Text(r.text('expired', '0'))),
              StatTile(label: context.t('المتبقي'), child: Text(r.text('remaining', '0'))),
            ]),
            PageHeading(context.t('الحقوق')),
            if (list.isEmpty)
              EmptyCard(icon: LucideIcons.ticket, title: context.t('لا توجد حقوق اكتتاب'), text: context.t('تظهر هنا حقوق زيادات رأس المال المسجلة على أسهمك.'))
            else
              for (final x in list) RightsPositionCard(v: x),
            FootNote(context.t('الحقوق الممنوحة لا تكلفة لها: صافي البيع ربح محقق، ويضاف إلى نقدية المحفظة.')),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- Strategy Lab

/// «معمل الاستراتيجيات» (web StrategyLabPage): your price sources, stocks,
/// strategies and experiments (backtests on past prices): import prices,
/// build strategies, run an experiment and read its results.
class StrategyLabScreen extends StatelessWidget {
  const StrategyLabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('معمل الاستراتيجيات'),
      body: ServerView<(List<Json>, List<Json>, List<Json>, List<Json>)>(
        load: () => _withLabels(() async => (await repo.labSources(), await repo.labInstruments(), await repo.labStrategies(), await repo.labExperiments())),
        builder: (context, d, _) {
          final p = context.palette;
          final (sources, instruments, strategies, experiments) = d;
          final canRun = sources.isNotEmpty && instruments.isNotEmpty && strategies.isNotEmpty;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            StatGrid(children: [
              StatTile(label: context.t('مصادر الأسعار'), child: Text(context.count(sources.length))),
              StatTile(label: context.t('الأسهم'), child: Text(context.count(instruments.length))),
              StatTile(label: context.t('الاستراتيجيات'), child: Text(context.count(strategies.length))),
              StatTile(label: context.t('التجارب'), child: Text(context.count(experiments.length))),
            ]),
            const SizedBox(height: 12),
            if (canRun)
              PrimaryButton(label: context.t('تجربة جديدة'), icon: LucideIcons.play, onPressed: () => openForm(context, RunExperimentScreen(sources: sources, instruments: instruments, strategies: [for (final s in strategies) if (s['archivedAt'] == null) s])))
            else
              InfoCard(text: context.t('لتشغيل تجربة تحتاج مصدر أسعار وأسهماً مستوردة واستراتيجية.'), icon: LucideIcons.info),
            const SizedBox(height: 10),
            GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [
                NavRow(icon: LucideIcons.database, label: context.t('مصادر الأسعار'), value: '${sources.length}', onTap: () => pushPage(context, const LabSourcesScreen())),
                NavRow(icon: LucideIcons.fileUp, label: context.t('استيراد أسعار تاريخية (CSV)'), onTap: () => openForm(context, const PriceImportScreen())),
                NavRow(icon: LucideIcons.history, label: context.t('سجل استيراد الأسعار'), onTap: () => pushPage(context, const LabImportsScreen())),
                NavRow(icon: LucideIcons.chartCandlestick, label: context.t('الأسهم والأسعار المستوردة'), value: '${instruments.length}', onTap: () => pushPage(context, const LabInstrumentsScreen())),
                NavRow(icon: LucideIcons.flaskConical, label: context.t('الاستراتيجيات'), value: '${strategies.length}', onTap: () => pushPage(context, const StrategiesScreen())),
              ]),
            ),
            PageHeading(context.t('التجارب')),
            if (experiments.isEmpty)
              Text(context.t('لا توجد تجارب بعد'), style: TextStyle(color: p.textMuted))
            else
              FigureCard(children: [
                for (final e in experiments)
                  InkWell(
                    onTap: () => pushPage(context, ExperimentScreen(id: e.intOr('id'))),
                    child: FigureRow(
                      label: e.text('name', e.text('strategyName')),
                      hint: '${context.longDate(parseDay(e.text('periodFrom')))} → ${context.longDate(parseDay(e.text('periodTo')))} · ${context.t('{0} سهم', [e.intOr('instrumentCount')])}',
                      value: e.text('status') == 'completed' ? PercentText(e.objOr('metrics').str('totalReturnPercent')) : Text(context.t('بيانات غير كافية'), style: TextStyle(fontSize: 12, color: p.warning)),
                    ),
                  ),
              ]),
            FootNote(context.t('نتيجة الاختبار على أسعار سابقة لا تضمن نتائج مستقبلية.')),
          ]);
        },
      ),
    );
  }
}

class ExperimentScreen extends StatelessWidget {
  const ExperimentScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('التجربة'),
      actions: [
        IconButton(
          tooltip: context.t('حذف'),
          icon: const Icon(LucideIcons.trash2),
          onPressed: () async {
            if (!await confirmAction(context, title: context.t('حذف التجربة'), message: context.t('تُحذف نتيجة التجربة فقط.'), confirmLabel: context.t('حذف'))) return;
            if (context.mounted && await runAction(context, () => repo.deleteExperiment(id), 'تم الحذف') && context.mounted) Navigator.of(context).pop();
          },
        ),
      ],
      body: ServerView<Json>(
        load: () => repo.labExperiment(id),
        builder: (context, e, _) {
          final metrics = e.objOr('metrics');
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            Text(e.text('name', e.text('strategyName')), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.palette.textStrong)),
            Text('${e.text('sourceName')} · ${context.longDate(parseDay(e.text('periodFrom')))} → ${context.longDate(parseDay(e.text('periodTo')))}', style: TextStyle(color: context.palette.textMuted)),
            PageHeading(context.t('النتائج')),
            FigureCard(children: [for (final m in metrics.entries) if (m.value is! Map && m.value is! List) FigureRow(label: m.key, value: Text('${m.value ?? '—'}', textDirection: TextDirection.ltr))]),
            FootNote(context.t('نتيجة الاختبار على أسعار سابقة لا تضمن نتائج مستقبلية.')),
          ]);
        },
      ),
    );
  }
}

class RunExperimentScreen extends StatefulWidget {
  const RunExperimentScreen({super.key, required this.sources, required this.instruments, required this.strategies});

  final List<Json> sources;
  final List<Json> instruments;
  final List<Json> strategies;

  @override
  State<RunExperimentScreen> createState() => _RunExperimentScreenState();
}

class _RunExperimentScreenState extends State<RunExperimentScreen> with FormStateKit {
  late int _strategy = widget.strategies.first.intOr('id');
  late int _source = widget.sources.first.intOr('id');
  final Set<int> _instruments = {};
  DateTime _from = DateTime(DateTime.now().year - 3, 1, 1);
  DateTime _to = today();
  final _capital = TextEditingController(text: '100000');
  final _fee = TextEditingController(text: '0.5');
  final _maxOpen = TextEditingController(text: '5');

  @override
  void dispose() {
    _capital.dispose();
    _fee.dispose();
    _maxOpen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تجربة جديدة'),
        saveLabel: context.t('تشغيل'),
        phase: phase,
        dirty: true,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({
            if (_instruments.isEmpty) 'instrumentIds': 'اختر سهمًا واحدًا على الأقل',
            if (num.tryParse(_capital.text.trim()) == null) 'assumptions.initialCapital': 'قيمة غير صالحة',
            if (num.tryParse(_fee.text.trim()) == null) 'assumptions.feePercent': 'قيمة غير صالحة',
            if (int.tryParse(_maxOpen.text.trim()) == null) 'assumptions.maxOpenPositions': 'قيمة غير صالحة',
          })) {
            return;
          }
          submit(
            () async {
              final short = context.t('بيانات غير كافية: يلزم {0} يوم تداول على الأقل لكل سهم في الفترة.');
              final r = await Repos.of(context).parity.invest.runExperiment({
              'strategyId': _strategy,
              'sourceId': _source,
              'priceBasis': 'as_traded_app_adjusted',
              'instrumentIds': _instruments.toList(),
              'periodFrom': isoDay(_from),
              'periodTo': isoDay(_to),
              'assumptions': {'initialCapital': num.parse(_capital.text.trim()), 'feePercent': num.parse(_fee.text.trim()), 'minFee': 0, 'slippagePercent': 0, 'sizing': {'kind': 'equal_slots'}, 'maxOpenPositions': int.parse(_maxOpen.text.trim()), 'unexplainedJumps': 'exclude'},
              'benchmarkInstrumentId': null,
              });
              // Not enough prices for the chosen period and stocks: nothing is saved; say why.
              if (r['status'] == 'insufficient_data') {
                final d = r.objOr('detail');
                throw WriteFailure(message: short.replaceAll('{0}', '${d.intOr('minimumBars')}'));
              }
            },
            'اكتملت التجربة',
          );
        },
        children: [
          ChoiceGroup(label: context.t('الاستراتيجية'), children: [for (final s in widget.strategies) ChoicePill(label: s.text('name'), selected: _strategy == s.intOr('id'), onTap: () => setState(() => _strategy = s.intOr('id')))]),
          FormSection(child: ChoiceGroup(label: context.t('مصدر الأسعار'), children: [for (final s in widget.sources) ChoicePill(label: s.text('name'), selected: _source == s.intOr('id'), onTap: () => setState(() => _source = s.intOr('id')))])),
          FormSection(
            child: ChoiceGroup(label: context.t('الأسهم'), error: err('instrumentIds'), children: [
              for (final i in widget.instruments) ChoicePill(label: i.text('symbol', i.text('name')), selected: _instruments.contains(i.intOr('id')), onTap: () => setState(() => _instruments.contains(i.intOr('id')) ? _instruments.remove(i.intOr('id')) : _instruments.add(i.intOr('id')))),
            ]),
          ),
          FormSection(child: PickDate(label: context.t('من'), value: _from, onChanged: (d) => setState(() => _from = d))),
          FormSection(child: PickDate(label: context.t('إلى'), value: _to, error: err('periodTo'), onChanged: (d) => setState(() => _to = d))),
          FormSection(child: MallyTextField(label: context.t('رأس المال الافتراضي'), controller: _capital, ltr: true, keyboardType: TextInputType.number, error: err('assumptions.initialCapital'))),
          FormSection(child: MallyTextField(label: context.t('العمولة لكل عملية %'), controller: _fee, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('assumptions.feePercent'))),
          FormSection(child: MallyTextField(label: context.t('أقصى عدد مراكز مفتوحة'), controller: _maxOpen, ltr: true, keyboardType: TextInputType.number, error: err('assumptions.maxOpenPositions'))),
        ],
      );
}

// ---------------------------------------------------------------- Thndr import

/// «استيراد ثاندر» (web ThndrImportPage): the Orders and Transactions tables
/// exported from Thndr (a file, or the tables pasted) → the server matches
/// them with the portfolio (what is new, what is already recorded) → import
/// only the new rows, after you saw the plan.
class ThndrImportScreen extends StatefulWidget {
  const ThndrImportScreen({super.key, required this.portfolioId, required this.name});

  final int portfolioId;
  final String name;

  @override
  State<ThndrImportScreen> createState() => _ThndrImportScreenState();
}

class _ThndrImportScreenState extends State<ThndrImportScreen> {
  final _orders = TextEditingController();
  final _transactions = TextEditingController();
  PickedFile? _file;
  Json? _plan;
  Json? _done;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _orders.dispose();
    _transactions.dispose();
    super.dispose();
  }

  Future<void> _run(bool commit) async {
    final repo = Repos.of(context).parity.invest;
    setState(() => (_busy = true, _error = null));
    try {
      final f = _file;
      final r = f != null
          ? await repo.thndrFile(widget.portfolioId, fileName: f.name, bytes: f.bytes, commit: commit)
          : await repo.thndrPaste(widget.portfolioId, orders: _orders.text, transactions: _transactions.text, commit: commit);
      if (!mounted) return;
      if (commit) Repos.of(context).changed();
      setState(() => commit ? _done = r : _plan = r.objOr('plan'));
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final plan = _plan;
    return PlanningScaffold(
      title: context.t('استيراد ثاندر'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        Text(context.t('إلى محفظة: {0}', [widget.name]), style: TextStyle(fontWeight: FontWeight.w700, color: p.textStrong)),
        if (_error != null) ...[const SizedBox(height: 8), InfoCard(text: context.t(_error!), icon: LucideIcons.circleAlert, tone: p.expense)],
        if (_done != null) ...[
          const SizedBox(height: 10),
          EmptyCard(icon: LucideIcons.circleCheck, title: context.t('تم الاستيراد'), text: context.t('سُجّلت {0} عملية · أسهم جديدة {1}', [_done!.intOr('recorded'), _done!.intOr('stocksAdded')])),
        ] else ...[
          const SizedBox(height: 10),
          GlassSurface(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Icon(_file == null ? LucideIcons.fileSpreadsheet : LucideIcons.fileCheck, color: _file == null ? p.textFaint : p.income),
              const SizedBox(width: 10),
              Expanded(child: Text(_file?.name ?? context.t('ملف Excel من ثاندر (اختياري)'), style: TextStyle(color: p.text))),
              TextButton(
                onPressed: () async {
                  try {
                    final f = await FileActions.instance.pick(types: const ['application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'application/vnd.ms-excel', 'text/csv', 'application/octet-stream']);
                    if (f != null && mounted) setState(() => (_file = f, _plan = null));
                  } on FileActionFailure catch (e) {
                    if (context.mounted) showProblem(context, context.t(e.message));
                  }
                },
                child: Text(context.t(_file == null ? 'اختيار' : 'تغيير')),
              ),
            ]),
          ),
          if (_file == null) ...[
            const SizedBox(height: 10),
            Text(context.t('أو الصق الجدولين كما نسختهما من ثاندر:'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
            const SizedBox(height: 6),
            MallyTextField(label: context.t('جدول الأوامر (Orders)'), controller: _orders, maxLines: 5, ltr: true, onChanged: (_) => setState(() => _plan = null)),
            const SizedBox(height: 8),
            MallyTextField(label: context.t('جدول المعاملات (Transactions)'), controller: _transactions, maxLines: 5, ltr: true, onChanged: (_) => setState(() => _plan = null)),
          ],
          const SizedBox(height: 12),
          if (plan == null)
            PrimaryButton(label: context.t('معاينة'), icon: LucideIcons.scanSearch, phase: _busy ? ButtonPhase.loading : ButtonPhase.idle, onPressed: () => _run(false))
          else ...[
            StatGrid(children: [
              StatTile(label: context.t('جديد'), child: Text(context.count(plan.objOr('counts').intOr('new')), style: TextStyle(color: p.income))),
              StatTile(label: context.t('مسجل يدوياً'), child: Text(context.count(plan.objOr('counts').intOr('existing')))),
              StatTile(label: context.t('مستورد من قبل'), child: Text(context.count(plan.objOr('counts').intOr('imported')))),
              StatTile(label: context.t('النقدية بعد الاستيراد'), child: plan['cashAfter'] == null ? const Text('—') : SignedMoney(_m(plan, 'cashAfter'))),
            ]),
            if (plan.list('newStocks').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('أسهم ستُضاف: {0}', [plan.list('newStocks').map((s) => s.text('symbol')).join('، ')]), style: TextStyle(fontSize: 12.5, color: p.textMuted))),
            for (final v in plan.list('violations')) Text('• ${context.t(v.text('message'))}', style: TextStyle(fontSize: 12.5, color: p.expense)),
            for (final i in plan.list('issues').take(20)) Text('• ${context.t('صف {0}', [i.intOr('row')])}: ${context.t(i.text('message'))}', style: TextStyle(fontSize: 12, color: p.warning)),
            if (plan.list('entries').isNotEmpty) ...[
              PageHeading(context.t('العمليات')),
              FigureCard(children: [
                for (final e in plan.list('entries').take(60))
                  FigureRow(
                    label: '${_l(context, 'INVESTMENT_TX_LABELS', e.text('type'))}${e['symbol'] != null ? ' · ${e.text('symbol')}' : ''}',
                    hint: [context.longDate(parseDay(e.text('date'))), if (e['quantity'] != null) '${e.text('quantity')} × ${e.text('unitPrice')}', context.t(switch (e.text('status')) { 'new' => 'جديد', 'existing' => 'مسجل', _ => 'مستورد' })].join(' · '),
                    value: SignedMoney(_m(e, 'amount')),
                  ),
              ]),
            ],
            const SizedBox(height: 12),
            PrimaryButton(
              label: context.t('استيراد {0} عملية جديدة', [plan.objOr('counts').intOr('new')]),
              icon: LucideIcons.download,
              phase: _busy ? ButtonPhase.loading : ButtonPhase.idle,
              onPressed: plan.objOr('counts').intOr('new') == 0 || plan.list('violations').isNotEmpty ? null : () => _run(true),
            ),
          ],
          FootNote(context.t('لا يُسجَّل شيء قبل المعاينة والتأكيد؛ العمليات المسجلة من قبل لا تتكرر.')),
        ],
      ]),
    );
  }
}
