import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/surfaces.dart';
import '../payday/payday_forms.dart' show OptionalDateChoice, PickDate;
import '../planning/common.dart';
import '../wealth/kit.dart' show EmptyCard, moneyLabel, runAction;
import 'extras_kit.dart';

// «سحابات الادخار» (web /investments/clouds): named balances inside an investment portfolio
// that grow at the annual return the user sets (an assumption, compounded daily) — kept
// apart from the stocks' value. Every balance, estimate and projection is the server's.

const cloudIcons = {
  'cloud': ('سحابة', LucideIcons.cloud),
  'piggy': ('حصالة', LucideIcons.piggyBank),
  'home': ('منزل', LucideIcons.house),
  'car': ('سيارة', LucideIcons.car),
  'plane': ('سفر', LucideIcons.plane),
  'graduation': ('تعليم', LucideIcons.graduationCap),
  'heart': ('صحة', LucideIcons.heartPulse),
  'gift': ('هدية', LucideIcons.gift),
  'shield': ('طوارئ', LucideIcons.shield),
  'star': ('حلم', LucideIcons.star),
};

const _txLabels = {'deposit': 'إيداع', 'withdrawal': 'سحب', 'return': 'عائد مستلم فعلياً'};

IconData cloudIcon(String key) => (cloudIcons[key] ?? cloudIcons['cloud']!).$2;

Money _m(Json j, String k) => Money.parse(j.text(k, '0'));

/// The wallets a savings cloud's money can come from or go to (id, name, balance): every active wallet but a
/// credit card's ledger. A credit card is recognised by its card link (`isCreditCard` in /wallets), never by
/// the wallet type: a wallet of type "card" with no credit card holds money like any other (the server's rule).
List<(int, String, String)> cloudFundingWallets(List<Json> wallets) => [
      for (final w in wallets)
        if (w.text('status') == 'active' && !w.flag('isCreditCard')) (w.intOr('id'), w.text('name'), w.objOr('balance').text('balance', '0')),
    ];

class CloudsScreen extends StatefulWidget {
  const CloudsScreen({super.key});

  @override
  State<CloudsScreen> createState() => _CloudsScreenState();
}

class _CloudsScreenState extends State<CloudsScreen> {
  bool _archived = false;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return PlanningScaffold(
      title: context.t('سحابات الادخار'),
      actions: [IconButton(tooltip: context.t('سحابة جديدة'), icon: const Icon(LucideIcons.plus), onPressed: () => openExtraForm(context, const CloudFormScreen()))],
      body: ServerView<Json>(
        load: repo.clouds,
        builder: (context, o, _) {
          final p = context.palette;
          final all = [for (final c in (o['clouds'] as List? ?? const [])) c as Json];
          final active = [for (final c in all) if (c.objOr('cloud').text('status') == 'active') c];
          final archived = [for (final c in all) if (c.objOr('cloud').text('status') != 'active') c];
          final totals = o.objOr('totals');
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(
              context.t('أرصدة باسمك داخل المحفظة تنمو بنسبة سنوية تحددها أنت (عائد سنوي فعلي، مركّب يومياً). منفصلة عن قيمة الأسهم.'),
              style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted),
            ),
            const SizedBox(height: 12),
            if (all.isEmpty)
              EmptyCard(
                icon: LucideIcons.cloud,
                title: context.t('لا توجد سحابات بعد'),
                text: context.t('أنشئ سحابة باسم هدفك ونسبة العائد السنوي التي تتوقعها، وتابع العائد التقديري يومياً وشهرياً.'),
                action: OutlinedButton.icon(icon: const Icon(LucideIcons.plus, size: 16), label: Text(context.t('سحابة جديدة')), onPressed: () => openExtraForm(context, const CloudFormScreen())),
              )
            else ...[
              HeroSurface(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.t('{0} سحابة نشطة', [active.length]), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                  const SizedBox(height: 4),
                  Text(moneyLabel(context, _m(totals, 'balance')), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.textStrong)),
                  Text(context.t('شامل العائد التقديري'), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _Mini(label: context.t('صافي الإيداعات'), value: moneyLabel(context, _m(totals, 'netContributions')))),
                    Expanded(child: _Mini(label: context.t('يومياً (تقديري)'), value: moneyLabel(context, _m(totals, 'daily'), signed: true), color: p.income)),
                    Expanded(child: _Mini(label: context.t('شهرياً (تقديري)'), value: moneyLabel(context, _m(totals, 'month'), signed: true), color: p.income)),
                  ]),
                ]),
              ),
              const SizedBox(height: 12),
              for (final c in active) ...[_CloudCard(view: c), const SizedBox(height: 10)],
              if (archived.isNotEmpty)
                TextButton.icon(
                  icon: Icon(_archived ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 16),
                  label: Text(context.t('عرض المؤرشفة ({0})', [archived.length])),
                  onPressed: () => setState(() => _archived = !_archived),
                ),
              if (_archived) for (final c in archived) ...[_CloudCard(view: c), const SizedBox(height: 10)],
            ],
            const SizedBox(height: 6),
            Text(context.t('تقدير حسب النسبة السنوية التي أدخلتها — ليس مالاً مستلماً ولا ربحاً مضموناً.'), style: TextStyle(fontSize: 11.5, height: 1.5, color: p.textFaint)),
          ]);
        },
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 11, color: p.textMuted)),
      Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color ?? p.textStrong)),
    ]);
  }
}

class _CloudCard extends StatelessWidget {
  const _CloudCard({required this.view});

  final Json view;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = view.objOr('cloud');
    final replay = view.objOr('replay');
    final projection = view.objOr('projection');
    final goal = view['goalPercent'] as String?;
    final archived = c.text('status') != 'active';
    return Opacity(
      opacity: archived ? 0.65 : 1,
      child: GlassSurface(
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CloudDetailScreen(id: c.intOr('id')))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                IconTile(icon: cloudIcon(c.text('icon')), background: p.brandSoft, foreground: p.brandText, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.text('name'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                    Text('${c.text('portfolioName')} · ${projection.text('apy')}% ${context.t('سنوياً')}', style: TextStyle(fontSize: 12, color: p.textMuted)),
                  ]),
                ),
                if (archived) DotBadge(label: context.t('مؤرشفة'), background: p.neutralSoft, foreground: p.textMuted),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: _Mini(label: context.t('الرصيد'), value: moneyLabel(context, _m(replay, 'balance')))),
                Expanded(child: _Mini(label: context.t('يومياً'), value: moneyLabel(context, _m(projection, 'daily'), signed: true), color: p.income)),
                Expanded(child: _Mini(label: context.t('هذا الشهر ({0} يوماً)', [projection.intOr('monthDays')]), value: moneyLabel(context, _m(projection, 'month'), signed: true), color: p.income)),
              ]),
              if (goal != null) ...[
                const SizedBox(height: 10),
                Text(context.t('التقدم نحو هدف {0}', [moneyLabel(context, _m(c, 'goalAmount'))]), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                const SizedBox(height: 4),
                UsageBar(fraction: ((double.tryParse(goal) ?? 0) / 100).clamp(0, 1).toDouble(), color: p.brandText),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class CloudDetailScreen extends StatelessWidget {
  const CloudDetailScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return ServerView<Json>(
      load: () => repo.cloud(id),
      builder: (context, d, _) {
        final p = context.palette;
        final c = d.objOr('cloud');
        final replay = d.objOr('replay');
        final projection = d.objOr('projection');
        final active = c.text('status') == 'active';
        final txs = [for (final t in (d['transactions'] as List? ?? const [])) t as Json];
        final rates = [for (final r in (d['rates'] as List? ?? const [])) r as Json];
        final simulated = c.text('returnMode') == 'simulated';
        Future<void> menu(String v) async {
          switch (v) {
            case 'edit':
              await openExtraForm(context, CloudFormScreen(cloud: c));
            case 'rate':
              await openExtraForm(context, CloudRateScreen(cloudId: id, current: projection.text('apy')));
            case 'archive':
              await runAction(context, () => repo.cloudStatus(id, 'archived'), 'تمت أرشفة السحابة');
            case 'restore':
              await runAction(context, () => repo.cloudStatus(id, 'active'), 'أُعيد تفعيل السحابة');
            case 'delete':
              if (!await confirmAction(context, title: context.t('حذف {0}؟', [c.text('name')]), message: context.t('تُحذف السحابة وكل عملياتها ونسبها نهائياً. يُرفض الحذف إن كانت لها إيداعات أو سحوبات مرتبطة بمحافظك — اعكسها أو أرشف السحابة.'), confirmLabel: context.t('حذف نهائياً'))) return;
              if (!context.mounted) return;
              final nav = Navigator.of(context);
              if (await runAction(context, () => repo.deleteCloud(id), 'تم حذف السحابة')) nav.pop();
          }
        }

        return Scaffold(
          appBar: AppBar(
            backgroundColor: p.background,
            title: Text(c.text('name'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
            actions: [
              PopupMenuButton<String>(
                onSelected: menu,
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
                  if (active) PopupMenuItem(value: 'rate', child: Text(context.t('تغيير النسبة'))),
                  PopupMenuItem(value: active ? 'archive' : 'restore', child: Text(context.t(active ? 'أرشفة' : 'إعادة تفعيل'))),
                  PopupMenuItem(value: 'delete', child: Text(context.t('حذف'), style: TextStyle(color: p.expense))),
                ],
              ),
            ],
          ),
          body: AmbientBackground(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              HeroSurface(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(cloudIcon(c.text('icon')), size: 18, color: p.brandText),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${c.text('portfolioName')} · ${projection.text('apy')}% ${context.t('سنوياً')}', style: TextStyle(fontSize: 12.5, color: p.textMuted))),
                  ]),
                  const SizedBox(height: 6),
                  Text(context.t('الرصيد الحالي'), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  Text(moneyLabel(context, _m(replay, 'balance')), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: p.textStrong)),
                  if (simulated) Text(context.t('شامل العائد التقديري'), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _Mini(label: context.t('صافي الإيداعات'), value: moneyLabel(context, _m(replay, 'netContributions')))),
                    Expanded(
                      child: simulated
                          ? _Mini(label: context.t('العائد التقديري المتراكم'), value: moneyLabel(context, _m(replay, 'simulatedAccrued'), signed: true), color: p.income)
                          : _Mini(label: context.t('العوائد الفعلية المسجلة'), value: moneyLabel(context, _m(replay, 'recordedReturns'), signed: true), color: p.income),
                    ),
                  ]),
                  if (simulated) Padding(padding: const EdgeInsets.only(top: 4), child: Text(context.t('{0} يوم محسوب — محاكاة، ليس مالاً مستلماً', [replay.intOr('accrualDays')]), style: TextStyle(fontSize: 11.5, color: p.textFaint))),
                ]),
              ),
              const SizedBox(height: 12),
              if (active)
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton.tonalIcon(icon: const Icon(LucideIcons.arrowDownToLine, size: 16), label: Text(context.t('إيداع')), onPressed: () => openExtraForm(context, CloudMoveScreen(cloud: c, type: 'deposit'))),
                  FilledButton.tonalIcon(icon: const Icon(LucideIcons.arrowUpFromLine, size: 16), label: Text(context.t('سحب')), onPressed: () => openExtraForm(context, CloudMoveScreen(cloud: c, type: 'withdrawal'))),
                  if (!simulated) FilledButton.tonalIcon(icon: const Icon(LucideIcons.badgeCheck, size: 16), label: Text(context.t('تسجيل عائد فعلي')), onPressed: () => openExtraForm(context, CloudMoveScreen(cloud: c, type: 'return'))),
                ]),
              const SizedBox(height: 14),
              Text(context.t('النسبة والتقديرات'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
              const SizedBox(height: 8),
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  for (final (label, value) in [
                    (context.t('العائد السنوي المُدخل'), '${projection.text('apy')}%'),
                    (context.t('النسبة اليومية الفعلية'), '${projection.text('dailyRatePercent')}%'),
                    (context.t('ربح يومي تقديري'), moneyLabel(context, _m(projection, 'daily'), signed: true)),
                    (context.t('30 يوماً تقديراً'), moneyLabel(context, _m(projection, 'thirtyDay'), signed: true)),
                    (context.t('هذا الشهر ({0} يوماً)', [projection.intOr('monthDays')]), moneyLabel(context, _m(projection, 'month'), signed: true)),
                    (context.t('رصيد نهاية الشهر (بعد {0} يوماً)', [projection.intOr('daysLeftInMonth')]), moneyLabel(context, _m(projection, 'endOfMonthBalance'))),
                    (context.t('سنة'), moneyLabel(context, _m(projection, 'year'), signed: true)),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: p.textMuted))),
                        Text(value, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textStrong)),
                      ]),
                    ),
                  const SizedBox(height: 6),
                  Text(context.t('{0} التقديرات على الرصيد الحالي دون إيداعات أو سحوبات جديدة.', [context.t('تقدير حسب النسبة السنوية التي أدخلتها — ليس مالاً مستلماً ولا ربحاً مضموناً.')]), style: TextStyle(fontSize: 11.5, height: 1.5, color: p.textFaint)),
                ]),
              ),
              if (c['goalAmount'] != null) ...[
                const SizedBox(height: 12),
                GlassSurface(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(context.t('التقدم نحو هدف {0}', [moneyLabel(context, _m(c, 'goalAmount'))]), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
                    const SizedBox(height: 8),
                    UsageBar(fraction: ((double.tryParse(d.text('goalPercent', '0')) ?? 0) / 100).clamp(0, 1).toDouble(), color: p.brandText),
                    const SizedBox(height: 4),
                    Text('${d.text('goalPercent', '0')}%', style: TextStyle(fontSize: 12, color: p.textMuted)),
                  ]),
                ),
              ],
              const SizedBox(height: 16),
              Text(context.t('العمليات'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
              const SizedBox(height: 8),
              if (txs.isEmpty)
                Text(context.t('لا توجد عمليات'), style: TextStyle(color: p.textMuted))
              else
                GlassSurface(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    for (var i = 0; i < txs.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: p.divider),
                      _TxRow(tx: txs[i]),
                    ],
                  ]),
                ),
              const SizedBox(height: 16),
              Text(context.t('سجل النسب'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
              const SizedBox(height: 8),
              GlassSurface(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < rates.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.divider),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(children: [
                        Expanded(child: Text('${context.t('تسري من')} ${dayOf(rates[i]['effectiveFrom']) == null ? rates[i].text('effectiveFrom') : context.longDate(dayOf(rates[i]['effectiveFrom'])!)}', style: TextStyle(fontSize: 13, color: p.text))),
                        Text('${rates[i].text('apy')}%', style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
                      ]),
                    ),
                  ],
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

class _TxRow extends StatelessWidget {
  const _TxRow({required this.tx});

  final Json tx;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final type = tx.text('type');
    final reversed = tx['reversedAt'] != null;
    final date = dayOf(tx['date']);
    final out = type == 'withdrawal';
    final source = tx.flag('fromPortfolioCash') ? context.t('نقدية المحفظة الاستثمارية') : (tx['walletName'] as String?);
    return Opacity(
      opacity: reversed ? 0.6 : 1,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 8),
        child: Row(children: [
          Icon(out ? LucideIcons.arrowUpFromLine : (type == 'return' ? LucideIcons.badgeCheck : LucideIcons.arrowDownToLine), size: 17, color: out ? p.expense : p.income),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t(_txLabels[type] ?? type), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
              Text(
                [if (date != null) context.longDate(date), ?source, if (reversed) context.t('معكوسة'), if (tx['reversalReason'] != null) tx.text('reversalReason')].join(' · '),
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
            ]),
          ),
          Text(
            moneyLabel(context, Money.parse(tx.text('amount', '0')), signed: false),
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: reversed ? p.textFaint : (out ? p.expense : p.income), decoration: reversed ? TextDecoration.lineThrough : null),
          ),
          if (!reversed)
            IconButton(
              tooltip: context.t('عكس العملية'),
              icon: Icon(LucideIcons.undo2, size: 16, color: p.textMuted),
              onPressed: () async {
                final reason = await askReason(context, title: context.t('عكس {0}', [context.t(_txLabels[type] ?? type)]), message: context.t('تبقى في السجل مع السبب ولا تُحتسب.'), confirmLabel: context.t('عكس'));
                if (reason == null || !context.mounted) return;
                await runAction(context, () => Repos.of(context).parity.extras.reverseCloudMove(tx.intOr('id'), reason), 'تم عكس العملية');
              },
            ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- forms

/// A new cloud, or its settings (web CloudFormModal). The rate of an existing cloud changes from «تغيير النسبة».
class CloudFormScreen extends StatefulWidget {
  const CloudFormScreen({super.key, this.cloud});

  final Json? cloud;

  @override
  State<CloudFormScreen> createState() => _CloudFormScreenState();
}

class _CloudFormScreenState extends State<CloudFormScreen> with FormSaving {
  late final Json? _c = widget.cloud;
  late final _name = TextEditingController(text: _c?.text('name') ?? '');
  late final _description = TextEditingController(text: _c?['description'] as String? ?? '');
  final _apy = TextEditingController();
  final _starting = TextEditingController();
  late final _goal = TextEditingController(text: _c?['goalAmount'] as String? ?? '');
  late final _monthly = TextEditingController(text: _c?['monthlyTarget'] as String? ?? '');
  late String _icon = _c?.text('icon', 'cloud') ?? 'cloud';
  late String _displayMode = _c?.text('displayMode', 'daily') ?? 'daily';
  late String _returnMode = _c?.text('returnMode', 'simulated') ?? 'simulated';
  late DateTime? _planned = dayOf(_c?['plannedWithdrawalDate']);
  DateTime _start = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  int? _portfolioId;
  String _source = 'cash';
  List<(int, String, String)>? _portfolios;
  List<(int, String, String)> _wallets = const [];

  @override
  void initState() {
    super.initState();
    if (_c == null) WidgetsBinding.instance.addPostFrameCallback((_) => _loadChoices());
  }

  Future<void> _loadChoices() async {
    final repo = Repos.of(context).parity.extras;
    try {
      final overview = await repo.investments();
      final wallets = await repo.wallets();
      if (!mounted) return;
      setState(() {
        _portfolios = [
          for (final e in (overview['portfolios'] as List? ?? const []))
            if ((e as Json).objOr('portfolio').text('status') == 'active') (e.objOr('portfolio').intOr('id'), e.objOr('portfolio').text('name'), e.objOr('account').text('cash', '0')),
        ];
        _portfolioId = _portfolios!.isEmpty ? null : _portfolios!.first.$1;
        _wallets = cloudFundingWallets(wallets);
      });
    } on Exception {
      if (mounted) setState(() => _portfolios = const []);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _apy, _starting, _goal, _monthly]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) => amountText(c.text).isEmpty ? null : amountText(c.text);

  void _save() {
    final repo = Repos.of(context).parity.extras;
    final settings = <String, Object?>{
      'name': _name.text.trim(),
      'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
      'icon': _icon,
      'displayMode': _displayMode,
      'returnMode': _returnMode,
      'goalAmount': _opt(_goal),
      'monthlyTarget': _opt(_monthly),
      'plannedWithdrawalDate': _planned == null ? null : isoDay(_planned!),
    };
    final c = _c;
    if (c != null) {
      submit(() => repo.updateCloud(c.intOr('id'), settings), 'تم حفظ السحابة', local: {if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب'});
      return;
    }
    final starting = _opt(_starting);
    final body = <String, Object?>{
      ...settings,
      'portfolioId': _portfolioId,
      'apy': _apy.text.trim(),
      'startDate': isoDay(_start),
      'startingBalance': starting,
      'fromPortfolioCash': starting != null && _source == 'cash',
      'walletId': starting != null && int.tryParse(_source) != null ? int.parse(_source) : null,
    };
    submit(() => repo.createCloud(body), 'تم إنشاء السحابة', local: {
      if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
      if (_portfolioId == null) 'portfolioId': 'اختر المحفظة',
      if (_apy.text.trim().isEmpty) 'apy': 'هذا الحقل مطلوب',
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final creating = _c == null;
    return FormPage(
      title: creating ? context.t('سحابة ادخار جديدة') : context.t('تعديل {0}', [_c.text('name')]),
      saveLabel: context.t(creating ? 'إنشاء السحابة' : 'حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formMessage,
      onSave: _save,
      children: [
        if (creating) ...[
          if (_portfolios == null)
            const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
          else if (_portfolios!.isEmpty)
            Text(context.t('أنشئ محفظة استثمارية نشطة أولاً.'), style: TextStyle(color: p.warning))
          else
            ChoiceGroup(label: context.t('المحفظة'), error: err('portfolioId'), children: [
              for (final (id, name, _) in _portfolios!) ChoicePill(label: name, selected: _portfolioId == id, onTap: () => setState(() => _portfolioId = id)),
            ]),
          const SizedBox(height: 18),
        ],
        MallyTextField(label: context.t('اسم السحابة'), controller: _name, maxLength: 60, hint: context.t('مثال: صندوق الطوارئ'), error: err('name'), onChanged: (_) => touch()),
        FormSection(
          child: ChoiceGroup(label: context.t('الأيقونة'), children: [
            for (final e in cloudIcons.entries) ChoicePill(label: context.t(e.value.$1), icon: e.value.$2, selected: _icon == e.key, onTap: () => setState(() => _icon = e.key)),
          ]),
        ),
        if (creating) ...[
          FormSection(
            child: MallyTextField(
              label: context.t('العائد السنوي الفعلي (%)'),
              controller: _apy,
              ltr: true,
              hint: context.t('من 0 إلى 100 — نسبتك أنت'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              error: err('apy'),
              onChanged: (_) => touch(),
            ),
          ),
          FormSection(child: PickDate(label: context.t('تاريخ البداية'), value: _start, error: err('startDate'), onChanged: (d) => setState(() => _start = d))),
          FormSection(child: MoneyField(label: context.t('الرصيد الابتدائي'), controller: _starting, hint: context.t('اختياري'), error: err('startingBalance'), onChanged: (_) => touch())),
          if (amountText(_starting.text).isNotEmpty)
            FormSection(
              top: 12,
              child: ChoiceGroup(label: context.t('من أين يأتي المبلغ؟'), error: err('walletId') ?? err('fromPortfolioCash'), children: [
                ChoicePill(
                  label: '${context.t('نقدية المحفظة الاستثمارية')}${_portfolioCash == null ? '' : context.t(' — {0} متاحة', [moneyLabel(context, Money.parse(_portfolioCash!))])}',
                  selected: _source == 'cash',
                  onTap: () => setState(() => _source = 'cash'),
                ),
                for (final (id, name, balance) in _wallets)
                  ChoicePill(label: context.t('محفظة شخصية: {0} — {1}', [name, moneyLabel(context, Money.parse(balance))]), selected: _source == '$id', onTap: () => setState(() => _source = '$id')),
                ChoicePill(label: context.t('من خارج التطبيق (تسجيل فقط — رأس مال جديد)'), selected: _source == 'outside', onTap: () => setState(() => _source = 'outside')),
              ]),
            ),
        ],
        FormSection(
          child: ChoiceGroup(label: context.t('حساب العائد'), children: [
            ChoicePill(label: context.t('عائد تقديري يحسبه التطبيق'), selected: _returnMode == 'simulated', onTap: () => setState(() => _returnMode = 'simulated')),
            ChoicePill(label: context.t('أسجّل العائد الفعلي بنفسي'), selected: _returnMode == 'recorded', onTap: () => setState(() => _returnMode = 'recorded')),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(context.t('«تقديري»: يضيف التطبيق العائد المتوقع للرصيد. «فعلي»: تسجّل ما يُضاف لك فعلاً، والتقدير للعرض فقط.'), style: TextStyle(fontSize: 12, height: 1.5, color: p.textFaint)),
        ),
        FormSection(
          child: ChoiceGroup(label: context.t('طريقة العرض'), children: [
            ChoicePill(label: context.t('يومي / مرن'), selected: _displayMode == 'daily', onTap: () => setState(() => _displayMode = 'daily')),
            ChoicePill(label: context.t('شهري'), selected: _displayMode == 'monthly', onTap: () => setState(() => _displayMode = 'monthly')),
          ]),
        ),
        FormSection(child: MoneyField(label: context.t('هدف الادخار (اختياري)'), controller: _goal, error: err('goalAmount'), onChanged: (_) => touch())),
        FormSection(child: MoneyField(label: context.t('هدف شهري (اختياري)'), controller: _monthly, error: err('monthlyTarget'), onChanged: (_) => touch())),
        FormSection(child: OptionalDateChoice(label: context.t('تاريخ سحب مخطط (اختياري)'), value: _planned, error: err('plannedWithdrawalDate'), onChanged: (d) => setState(() => _planned = d))),
        FormSection(child: MallyTextField(label: context.t('وصف (اختياري)'), controller: _description, maxLines: 2, maxLength: 300, error: err('description'), onChanged: (_) => touch())),
      ],
    );
  }

  String? get _portfolioCash => _portfolios?.where((e) => e.$1 == _portfolioId).firstOrNull?.$3;
}

/// A deposit, a withdrawal or a return actually received (web CloudTransactionModal).
class CloudMoveScreen extends StatefulWidget {
  const CloudMoveScreen({super.key, required this.cloud, required this.type});

  final Json cloud;
  final String type;

  @override
  State<CloudMoveScreen> createState() => _CloudMoveScreenState();
}

class _CloudMoveScreenState extends State<CloudMoveScreen> with FormSaving {
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  String _source = 'cash';
  List<(int, String, String)> _wallets = const [];
  String? _cash;

  bool get _return => widget.type == 'return';
  bool get _deposit => widget.type == 'deposit';

  @override
  void initState() {
    super.initState();
    if (!_return) WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final repo = Repos.of(context).parity.extras;
    try {
      final overview = await repo.investments();
      final wallets = await repo.wallets();
      if (!mounted) return;
      setState(() {
        _cash = [
          for (final e in (overview['portfolios'] as List? ?? const []))
            if ((e as Json).objOr('portfolio').intOr('id') == widget.cloud.intOr('portfolioId')) e.objOr('account').text('cash', '0'),
        ].firstOrNull;
        _wallets = cloudFundingWallets(wallets);
      });
    } on Exception {
      // The choices stay: the portfolio's cash and outside the app.
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final amount = amountText(_amount.text);
    final body = <String, Object?>{
      'type': widget.type,
      'amount': amount,
      'date': isoDay(_date),
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      'fromPortfolioCash': !_return && _source == 'cash',
      'walletId': !_return && int.tryParse(_source) != null ? int.parse(_source) : null,
    };
    final repo = Repos.of(context).parity.extras;
    submit(() => repo.cloudMove(widget.cloud.intOr('id'), body), context.t('تم تسجيل {0}', [context.t(_txLabels[widget.type]!)]), local: {if (amount.isEmpty) 'amount': 'هذا الحقل مطلوب'});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = widget.cloud.text('name');
    final dir = _deposit ? 'من' : 'إلى';
    return FormPage(
      title: _return ? context.t('تسجيل عائد فعلي') : context.t(_deposit ? 'إيداع في {0}' : 'سحب من {0}', [name]),
      saveLabel: context.t('تسجيل'),
      phase: phase,
      dirty: dirty,
      formError: formMessage,
      onSave: _save,
      children: [
        MoneyField(label: context.t('المبلغ'), controller: _amount, large: true, error: err('amount'), onChanged: (_) => touch()),
        FormSection(child: PickDate(label: context.t('التاريخ'), value: _date, error: err('date'), onChanged: (d) => setState(() => _date = d))),
        if (_return)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(context.t('العائد الذي أُضيف لك فعلاً (من كشف الحساب). عائد واحد لكل يوم؛ يُضاف لرصيد السحابة كربح فعلي.'), style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)),
          )
        else
          FormSection(
            child: ChoiceGroup(label: context.t(_deposit ? 'من أين يأتي المبلغ؟' : 'إلى أين يذهب المبلغ؟'), error: err('walletId') ?? err('fromPortfolioCash'), children: [
              ChoicePill(
                label: '${context.t(dir)} ${context.t('نقدية المحفظة الاستثمارية')}${_cash == null ? '' : context.t(' — {0} متاحة', [moneyLabel(context, Money.parse(_cash!))])}',
                selected: _source == 'cash',
                onTap: () => setState(() => _source = 'cash'),
              ),
              for (final (id, wname, balance) in _wallets)
                ChoicePill(label: '${context.t(dir)} ${context.t('محفظة شخصية: {0} — {1}', [wname, moneyLabel(context, Money.parse(balance))])}', selected: _source == '$id', onTap: () => setState(() => _source = '$id')),
              ChoicePill(
                label: context.t(_deposit ? 'من خارج التطبيق (تسجيل فقط — رأس مال جديد)' : 'إلى خارج التطبيق (تسجيل فقط)'),
                selected: _source == 'outside',
                onTap: () => setState(() => _source = 'outside'),
              ),
            ]),
          ),
        if (_source == 'outside' && !_return)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              context.t(_deposit ? 'لا تتحرك نقدية المحفظة ولا أي محفظة شخصية؛ يُحسب المبلغ رأس مال جديداً دخل الحساب.' : 'لا تتحرك نقدية المحفظة ولا أي محفظة شخصية؛ يُحسب المبلغ خارجاً من الحساب.'),
              style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted),
            ),
          ),
        FormSection(child: MallyTextField(label: context.t('ملاحظة (اختياري)'), controller: _notes, maxLength: 300, error: err('notes'), onChanged: (_) => touch())),
      ],
    );
  }
}

/// A new annual rate from a date on (web «تغيير النسبة»): the days before keep their rate.
class CloudRateScreen extends StatefulWidget {
  const CloudRateScreen({super.key, required this.cloudId, required this.current});

  final int cloudId;
  final String current;

  @override
  State<CloudRateScreen> createState() => _CloudRateScreenState();
}

class _CloudRateScreenState extends State<CloudRateScreen> with FormSaving {
  late final _apy = TextEditingController(text: widget.current);
  DateTime _from = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  @override
  void dispose() {
    _apy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return FormPage(
      title: context.t('تغيير النسبة السنوية'),
      saveLabel: context.t('حفظ النسبة'),
      phase: phase,
      dirty: dirty,
      formError: formMessage,
      onSave: () => submit(() => repo.cloudRate(widget.cloudId, {'apy': _apy.text.trim(), 'effectiveFrom': isoDay(_from)}), 'تم تغيير النسبة', local: {if (_apy.text.trim().isEmpty) 'apy': 'هذا الحقل مطلوب'}),
      children: [
        MallyTextField(
          label: context.t('النسبة السنوية الجديدة (%)'),
          controller: _apy,
          ltr: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          hint: context.t('من 0 إلى 100 — نسبتك أنت'),
          error: err('apy'),
          onChanged: (_) => touch(),
        ),
        FormSection(child: PickDate(label: context.t('تسري من'), value: _from, error: err('effectiveFrom'), onChanged: (d) => setState(() => _from = d))),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(context.t('تسري من اليوم أو بعده فقط؛ الأيام السابقة تبقى بنسبتها ولا يُعاد حساب عائدها.'), style: TextStyle(fontSize: 12, height: 1.5, color: context.palette.textMuted)),
        ),
      ],
    );
  }
}
