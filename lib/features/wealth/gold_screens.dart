import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../extras/gold_report_screen.dart';
import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../data/wealth/wealth_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../payday/payday_forms.dart' show PickDate;
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';
import 'kit.dart';

String purityLabel(BuildContext context, String metal, int karat) => metal == 'gold' ? context.t('عيار {0}', [karat]) : context.t('فضة {0}', [karat]);

/// «الذهب والفضة» (web GoldPage): each piece at its cost, its current sale
/// value where a price exists (never estimated), the average cost per gram,
/// the gain, the sales and their realized profit, and today's prices.
class GoldScreen extends StatefulWidget {
  const GoldScreen({super.key, this.metal = 'gold'});

  final String metal;

  @override
  State<GoldScreen> createState() => _GoldScreenState();
}

class _GoldScreenState extends State<GoldScreen> {
  late String _metal = widget.metal;

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('الذهب والفضة'),
      actions: [
        IconButton(tooltip: context.t('حاسبة الذهب'), icon: const Icon(LucideIcons.calculator), onPressed: () => pushPage(context, const GoldCalculatorScreen())),
        IconButton(tooltip: context.t('تقرير الذهب'), icon: const Icon(LucideIcons.chartColumn), onPressed: () => pushPage(context, GoldReportScreen(metal: _metal))),
        IconButton(tooltip: context.t('شراء'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, GoldBuyFormScreen(metal: _metal))),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Segmented<String>(options: [('gold', context.t('الذهب')), ('silver', context.t('الفضة'))], value: _metal, onChanged: (m) => setState(() => _metal = m)),
        ),
      ),
      body: ServerView<GoldOverview>(reloadKey: _metal, load: () => repos.wealth.gold(_metal), builder: (context, g, _) => _GoldBody(g: g)),
    );
  }
}

class _GoldBody extends StatelessWidget {
  const _GoldBody({required this.g});

  final GoldOverview g;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repos = Repos.of(context);
    final metal = g.metal;
    final held = [for (final x in g.pieces) if (!x.soldOut) x];
    final soldOut = [for (final x in g.pieces) if (x.soldOut) x];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      StatGrid(children: [
        StatTile(label: context.t('الوزن المحتفظ به'), child: Text(context.t('{0} جم', [g.totalGrams]))),
        StatTile(label: context.t('تكلفة الشراء'), child: SignedMoney(g.totalInvested)),
        StatTile(label: context.t('القيمة الحالية'), hint: g.unvaluedCount > 0 ? context.t('{0} قطعة بتكلفتها (بدون سعر)', [g.unvaluedCount]) : null, child: SignedMoney(g.estimatedValue)),
        StatTile(label: context.t('ربح/خسارة غير محققة'), hint: g.profitPercent == null ? null : '${g.profitPercent}%', child: SignedMoney(g.totalProfit, signed: true)),
        StatTile(label: context.t('متوسط تكلفة الجرام'), child: g.averagePricePerGram == null ? const Text('—') : SignedMoney(g.averagePricePerGram!)),
        StatTile(label: context.t('ربح محقق من البيع'), hint: g.realizedPercent == null ? null : '${g.realizedPercent}%', child: SignedMoney(g.realizedProfit, signed: true)),
      ]),
      PageHeading(
        context.t('أسعار اليوم'),
        action: TextButton.icon(onPressed: () => openForm(context, GoldPriceFormScreen(metal: metal)), icon: const Icon(LucideIcons.pencil, size: 15), label: Text(context.t('تسجيل سعر'))),
      ),
      if (g.latestPrices.isEmpty)
        Notice(text: context.t('لا يوجد سعر مسجل: تُحسب القطع بتكلفتها حتى تسجل سعر اليوم.'), tone: Tone.warn)
      else
        FigureCard(children: [
          for (final pr in g.latestPrices)
            FigureRow(
              label: purityLabel(context, metal, pr.karat),
              hint: context.longDate(pr.date),
              value: Text('${context.t('بيع')} ${moneyLabel(context, pr.sell)} · ${context.t('شراء')} ${moneyLabel(context, pr.buy)}', textAlign: TextAlign.end, style: const TextStyle(fontSize: 12.5)),
            ),
        ]),
      PageHeading(context.t('القطع')),
      if (held.isEmpty)
        EmptyCard(
          icon: LucideIcons.gem,
          title: context.t(metal == 'gold' ? 'لا يوجد ذهب بعد' : 'لا توجد فضة بعد'),
          text: context.t('سجّل كل شراء بوزنه وعياره وسعره، فيُحسب متوسط التكلفة والربح عند وجود سعر.'),
          action: PrimaryButton(label: context.t('شراء'), icon: LucideIcons.plus, onPressed: () => openForm(context, GoldBuyFormScreen(metal: metal))),
        )
      else
        for (final x in held) ...[_PieceCard(piece: x, metal: metal), const SizedBox(height: 10)],
      if (g.sales.isNotEmpty) ...[
        PageHeading(context.t('المبيعات')),
        FigureCard(children: [
          for (final s in g.sales)
            FigureRow(
              label: '${context.longDate(s.date)} · ${context.t('{0} جم', [s.weightGrams])}',
              hint: [
                context.t('صافي {0}', [moneyLabel(context, s.netProceeds)]),
                if (s.costOfSold != null) context.t('التكلفة {0}', [moneyLabel(context, s.costOfSold!)]),
              ].join(' · '),
              value: Row(mainAxisSize: MainAxisSize.min, children: [
                s.realizedProfit == null ? Text(context.t('غير متاح')) : SignedMoney(s.realizedProfit!, signed: true),
                PopupMenuButton<String>(
                  tooltip: context.t('إجراءات البيع'),
                  padding: EdgeInsets.zero,
                  icon: Icon(LucideIcons.ellipsisVertical, size: 18, color: p.textMuted),
                  onSelected: (v) async {
                    if (v == 'edit') return openForm(context, GoldSellFormScreen(metal: metal, sale: s));
                    if (await confirmAction(context, title: context.t('حذف البيع'), message: context.t('يعود الوزن المباع للقطعة، ويُلغى أثره على المحفظة إن وُجد.'), confirmLabel: context.t('حذف')) && context.mounted) {
                      await runAction(context, () => repos.wealth.deleteGoldSale(s.id), 'تم حذف البيع');
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'edit', child: Text(context.t('تعديل البيع'))),
                    PopupMenuItem(value: 'delete', child: Text(context.t('حذف البيع'))),
                  ],
                ),
              ]),
            ),
        ]),
      ],
      if (soldOut.isNotEmpty) ...[
        PageHeading(context.t('قطع بيعت بالكامل')),
        FigureCard(children: [
          for (final x in soldOut)
            FigureRow(
              label: '${purityLabel(context, metal, x.karat)} · ${context.t('{0} جم', [x.weightGrams])}',
              hint: context.longDate(x.date),
              value: Row(mainAxisSize: MainAxisSize.min, children: [
                SignedMoney(x.purchasePrice),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: context.t('تعديل الشراء'),
                  icon: Icon(LucideIcons.pencil, size: 16, color: p.textMuted),
                  onPressed: () => openForm(context, GoldBuyFormScreen(metal: metal, piece: x)),
                ),
              ]),
            ),
        ]),
      ],
      FootNote(context.t('الذهب والفضة أصول: الشراء ليس مصروفاً والبيع ليس دخلاً. القيمة الحالية من سعر البيع المسجل للعيار نفسه (أو قائمة الأوزان)، وبدون سعر تُحسب القطعة بتكلفتها — لا يُقدَّر أي سعر.')),
    ]);
  }
}

class _PieceCard extends StatelessWidget {
  const _PieceCard({required this.piece, required this.metal});

  final GoldPiece piece;
  final String metal;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final x = piece;
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${purityLabel(context, metal, x.karat)} · ${context.t('{0} جم', [x.remainingGrams])}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
              Text([context.longDate(x.date), if (x.description != null) x.description!, if (x.walletName != null) x.walletName!].join(' · '), style: TextStyle(fontSize: 12, color: p.textMuted)),
            ]),
          ),
          PopupMenuButton<String>(
            tooltip: context.t('إجراءات'),
            onSelected: (v) async {
              final repos = Repos.of(context);
              if (v == 'sell') return openForm(context, GoldSellFormScreen(piece: x, metal: metal));
              if (v == 'edit') return openForm(context, GoldBuyFormScreen(metal: metal, piece: x));
              if (await confirmAction(context, title: context.t('حذف الشراء'), message: context.t('تُحذف القطعة، ويعود ثمنها للمحفظة إن كان منها.'), confirmLabel: context.t('حذف')) && context.mounted) {
                await runAction(context, () => repos.wealth.deleteGold(x.id), 'تم الحذف');
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'sell', child: Text(context.t('بيع'))),
              PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
              PopupMenuItem(value: 'delete', child: Text(context.t('حذف'))),
            ],
          ),
        ]),
        const SizedBox(height: 8),
        KeyValue(context.t('التكلفة المتبقية'), SignedMoney(x.remainingCost)),
        if (x.pricePerGram != null) KeyValue(context.t('تكلفة الجرام'), SignedMoney(x.pricePerGram!)),
        KeyValue(context.t('القيمة الحالية'), x.saleValue == null ? Text(context.t('بدون سعر — بتكلفتها')) : SignedMoney(x.saleValue!)),
        if (x.profit != null) KeyValue(context.t('ربح/خسارة غير محققة'), Row(mainAxisSize: MainAxisSize.min, children: [SignedMoney(x.profit!, signed: true), const SizedBox(width: 6), PercentText(x.profitPercent)])),
        if (!Money.parse(x.soldGrams).isZero) KeyValue(context.t('بيع منها'), Text(context.t('{0} جم', [x.soldGrams]))),
      ]),
    );
  }
}

/// The gold calculator (web GoldCalculatorTable), one per karat: each weight's buy and sell price at that karat's day
/// price, with its own commission (المصنعية) and cash back per gram. Rows are added, edited and deleted here too; a row
/// values the pieces of its karat and exact weight.
class GoldCalculatorScreen extends StatefulWidget {
  const GoldCalculatorScreen({super.key});

  @override
  State<GoldCalculatorScreen> createState() => _GoldCalculatorScreenState();
}

class _GoldCalculatorScreenState extends State<GoldCalculatorScreen> {
  int _karat = 24;

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('حاسبة الذهب'),
      actions: [IconButton(tooltip: context.t('إضافة صف'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, GoldCalculatorRowFormScreen(karat: _karat)))],
      body: ServerView<GoldCalculator>(
        key: ValueKey(_karat),
        load: () => repos.wealth.goldCalculator(karat: _karat),
        builder: (context, c, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          ChoiceGroup(label: context.t('العيار'), children: [
            for (final k in goldCalculatorKarats)
              ChoicePill(
                label: (c.rowCounts[k] ?? 0) > 0 ? '${context.t('عيار {0}', [k])} (${c.rowCounts[k]})' : context.t('عيار {0}', [k]),
                selected: _karat == k,
                onTap: () => setState(() => _karat = k),
              ),
          ]),
          const SizedBox(height: 12),
          if (c.buyPricePerGram == null)
            Notice(
              text: context.t('سجّل سعر عيار {0} اليوم لتظهر أسعار الشراء والبيع.', [_karat]),
              tone: Tone.warn,
              action: TextButton(onPressed: () => openForm(context, GoldPriceFormScreen(metal: 'gold', karat: _karat)), child: Text(context.t('تسجيل سعر'))),
            )
          else
            StatGrid(children: [
              StatTile(label: context.t('سعر شراء جرام {0}', [_karat]), hint: c.priceDate == null ? null : context.longDate(c.priceDate!), child: SignedMoney(c.buyPricePerGram!)),
              StatTile(label: context.t('سعر بيع جرام {0}', [_karat]), child: SignedMoney(c.sellPricePerGram!)),
            ]),
          PageHeading(context.t('الأوزان — عيار {0}', [_karat])),
          if (c.rows.isEmpty)
            EmptyCard(
              icon: LucideIcons.calculator,
              title: context.t('لا توجد صفوف لعيار {0}', [_karat]),
              text: context.t('أضف وزناً بعمولته (المصنعية) والكاش باك للجرام؛ يُحسب سعراه من سعر عيار {0}.', [_karat]),
              action: PrimaryButton(label: context.t('إضافة صف'), icon: LucideIcons.plus, onPressed: () => openForm(context, GoldCalculatorRowFormScreen(karat: _karat))),
            )
          else
            FigureCard(children: [
              for (final r in c.rows)
                InkWell(
                  onTap: () => openForm(context, GoldCalculatorRowFormScreen(karat: _karat, row: r)),
                  child: FigureRow(
                    label: context.t('{0} جم', [r.weight]),
                    hint: context.t('مصنعية {0} · كاش باك {1} للجرام', [r.commission, r.cashback]),
                    value: r.buy == null ? const Text('—') : Text('${context.t('شراء')} ${moneyLabel(context, r.buy!)}\n${context.t('بيع')} ${moneyLabel(context, r.sell ?? Money.zero)}', textAlign: TextAlign.end, style: const TextStyle(fontSize: 12.5)),
                  ),
                ),
            ]),
          FootNote(context.t('سعر الشراء = الوزن × (سعر الجرام + المصنعية)، وسعر البيع = الوزن × (سعر البيع + الكاش باك). لكل عيار صفوفه وسعره، وسعر البيع يقيّم قطعك من نفس العيار والوزن تماماً.')),
        ]),
      ),
    );
  }
}

/// A calculator row of one karat: its weight, commission and cash back per gram (its prices are worked out by the
/// server). Editing keeps its karat; deleting values its pieces from the weight list again.
class GoldCalculatorRowFormScreen extends StatefulWidget {
  const GoldCalculatorRowFormScreen({super.key, required this.karat, this.row});

  final int karat;
  final GoldCalculatorRow? row;

  @override
  State<GoldCalculatorRowFormScreen> createState() => _GoldCalculatorRowFormScreenState();
}

class _GoldCalculatorRowFormScreenState extends State<GoldCalculatorRowFormScreen> with FormStateKit {
  late final _weight = TextEditingController(text: widget.row?.weight ?? '');
  late final _commission = TextEditingController(text: widget.row?.commission ?? '');
  late final _cashback = TextEditingController(text: widget.row?.cashback ?? '');

  @override
  void dispose() {
    for (final c in [_weight, _commission, _cashback]) {
      c.dispose();
    }
    super.dispose();
  }

  bool _amount(String t) => RegExp(r'^\d{1,12}(\.\d{1,4})?$').hasMatch(t.trim());

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    return FormPage(
      title: context.t(row == null ? 'إضافة صف — عيار {0}' : 'تعديل صف — عيار {0}', [widget.karat]),
      saveLabel: context.t(row == null ? 'إضافة' : 'حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        final found = {
          if (!decimalOk(_weight.text, decimals: 3)) 'weightGrams': 'أدخل وزناً صحيحاً (حتى 3 منازل)',
          if (!_amount(_commission.text)) 'commissionPerGram': 'أدخل رقماً صحيحاً (صفر أو أكثر)',
          if (!_amount(_cashback.text)) 'cashbackPerGram': 'أدخل رقماً صحيحاً (صفر أو أكثر)',
        };
        if (invalid(found)) return;
        final body = {'weightGrams': _weight.text.trim(), 'commissionPerGram': _commission.text.trim(), 'cashbackPerGram': _cashback.text.trim()};
        final wealth = Repos.of(context).wealth;
        submit(() => row == null ? wealth.addCalculatorRow({...body, 'karat': widget.karat}) : wealth.updateCalculatorRow(row.id, body), row == null ? 'تمت إضافة الصف' : 'تم حفظ الصف');
      },
      children: [
        MallyTextField(label: context.t('الوزن بالجرام'), controller: _weight, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('weightGrams'), onChanged: (_) => touch()),
        FormSection(child: MallyTextField(label: context.t('المصنعية/العمولة للجرام'), controller: _commission, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('commissionPerGram'), onChanged: (_) => touch())),
        FormSection(child: MallyTextField(label: context.t('الكاش باك للجرام'), controller: _cashback, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('cashbackPerGram'), onChanged: (_) => touch())),
        FormSection(child: Notice(text: context.t('سعرا الشراء والبيع يُحسبان من سعر عيار {0} اليوم. تعديل الصف يغيّر القيمة الحالية لقطعك بهذا الوزن والعيار، ولا يغيّر تكلفتها.', [widget.karat]))),
        if (row != null)
          FormSection(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: context.palette.expense),
                icon: const Icon(LucideIcons.trash2, size: 18),
                label: Text(context.t('حذف الصف')),
                onPressed: () async {
                  final ok = await confirmAction(
                    context,
                    title: context.t('حذف صف من الحاسبة'),
                    message: context.t('سيتم حذف صف {0} جم عيار {1} من الحاسبة. مشترياتك بهذا الوزن والعيار تُقيّم بعدها من قائمة أسعار الأوزان إن وُجد سعر، وإلا تُحسب بسعر شرائها.', [row.weight, widget.karat]),
                    confirmLabel: context.t('حذف'),
                  );
                  if (ok && context.mounted) submit(() => Repos.of(context).wealth.deleteCalculatorRow(row.id), 'تم حذف الصف');
                },
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- forms

/// A purchase: new, or [piece] edited (its metal stays; a piece partly sold keeps its karat — the server checks the rest).
class GoldBuyFormScreen extends StatefulWidget {
  const GoldBuyFormScreen({super.key, required this.metal, this.piece});

  final String metal;
  final GoldPiece? piece;

  @override
  State<GoldBuyFormScreen> createState() => _GoldBuyFormScreenState();
}

class _GoldBuyFormScreenState extends State<GoldBuyFormScreen> with FormStateKit {
  late final GoldPiece? _p = widget.piece;
  late final _weight = TextEditingController(text: _p?.weightGrams ?? '');
  late final _price = TextEditingController(text: _p == null ? '' : plainAmount(_p.purchasePrice));
  late final _perGram = TextEditingController(text: _p?.goldPricePerGram == null ? '' : plainAmount(_p!.goldPricePerGram!));
  late final _description = TextEditingController(text: _p?.description ?? '');
  late int _karat = _p?.karat ?? (widget.metal == 'gold' ? 21 : 999);
  late DateTime _on = _p?.date ?? today();
  late int? _walletId = _p?.walletId;
  List<Wallet>? _wallets;
  bool get _partlySold => _p != null && !Money.parse(_p.soldGrams).isZero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final w = await movableWallets(context);
      if (mounted) setState(() => _wallets = w);
    });
  }

  @override
  void dispose() {
    for (final c in [_weight, _price, _perGram, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_p != null ? 'تعديل الشراء' : widget.metal == 'gold' ? 'شراء ذهب' : 'شراء فضة'),
        saveLabel: context.t(_p != null ? 'حفظ' : 'إضافة'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          final found = {
            if (!decimalOk(_weight.text, decimals: 3)) 'weightGrams': 'الوزن بالجرام (حتى 3 منازل عشرية)',
            if (!amountOk(_price.text, allowZero: true)) 'purchasePrice': 'أدخل مبلغاً صحيحاً',
            if (_perGram.text.trim().isNotEmpty && !amountOk(_perGram.text)) 'goldPricePerGram': 'أدخل مبلغاً صحيحاً',
          };
          if (invalid(found)) return;
          final body = {
            'date': isoDay(_on),
            'karat': _karat,
            'weightGrams': _weight.text.trim(),
            'purchasePrice': _price.text.trim(),
            'goldPricePerGram': _perGram.text.trim().isEmpty ? null : _perGram.text.trim(),
            'walletId': _walletId,
            'description': _description.text.trim(),
          };
          final repos = Repos.of(context);
          final p = _p;
          submit(
            () => p == null ? repos.wealth.buyGold({...body, 'metal': widget.metal}) : repos.wealth.updateGold(p.id, body),
            p == null ? 'تمت إضافة الشراء' : 'تم حفظ التعديل',
          );
        },
        children: [
          ChoiceGroup(label: context.t(widget.metal == 'gold' ? 'العيار' : 'الدمغة'), children: [
            for (final k in widget.metal == 'gold' ? goldKarats : silverFineness) ChoicePill(label: '$k', selected: _karat == k, onTap: _partlySold ? null : () => setState(() => _karat = k)),
          ]),
          if (_partlySold) FormSection(child: Notice(text: context.t('بِيع {0} جم من هذه القطعة: عيارها ثابت، ووزنها لا يقل عن المباع، وتاريخها قبل أول بيع.', [_p!.soldGrams]))),
          FormSection(child: MallyTextField(label: context.t('الوزن (جرام)'), controller: _weight, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('weightGrams'), onChanged: (_) => touch())),
          FormSection(child: MoneyField(label: context.t('المبلغ المدفوع'), controller: _price, error: err('purchasePrice'), onChanged: (_) => touch())),
          FormSection(child: MoneyField(label: context.t('سعر الجرام يوم الشراء (اختياري)'), controller: _perGram, error: err('goldPricePerGram'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('التاريخ'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: WalletChoice(label: context.t('دُفع من محفظة (اختياري)'), wallets: _wallets, value: _walletId, noneLabel: 'بدون محفظة', onChanged: (v) => setState(() => _walletId = v))),
          FormSection(child: MallyTextField(label: context.t('الوصف (اختياري)'), controller: _description, maxLength: 200, hint: context.t('مثال: سبيكة 10 جرام'), onChanged: (_) => touch())),
          FormSection(child: Notice(text: context.t(_p != null ? 'تعديل المبلغ أو المحفظة أو التاريخ يعدّل أثره على المحفظة بنفس الفرق.' : 'الشراء ينقل المال من المحفظة إلى الذهب: أصل وليس مصروفاً، ويُحسب في صافي الثروة مرة واحدة.'))),
        ],
      );
}

/// A sale from [piece], or [sale] edited (the piece it comes from stays).
class GoldSellFormScreen extends StatefulWidget {
  const GoldSellFormScreen({super.key, this.piece, required this.metal, this.sale}) : assert(piece != null || sale != null);

  final GoldPiece? piece;
  final String metal;
  final GoldSale? sale;

  @override
  State<GoldSellFormScreen> createState() => _GoldSellFormScreenState();
}

class _GoldSellFormScreenState extends State<GoldSellFormScreen> with FormStateKit {
  late final GoldSale? _s = widget.sale;
  late final _weight = TextEditingController(text: _s?.weightGrams ?? widget.piece!.remainingGrams);
  late final _gross = TextEditingController(text: _s == null ? '' : plainAmount(_s.grossProceeds));
  late final _fees = TextEditingController(text: _s == null ? '0' : plainAmount(_s.saleFees));
  late DateTime _on = _s?.date ?? today();
  late int? _walletId = _s?.walletId;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final w = await movableWallets(context);
      if (mounted) setState(() => _wallets = w);
    });
  }

  @override
  void dispose() {
    for (final c in [_weight, _gross, _fees]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_s != null ? 'تعديل البيع' : 'بيع'),
        saveLabel: context.t(_s != null ? 'حفظ' : 'تسجيل البيع'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          final found = {
            if (!decimalOk(_weight.text, decimals: 3)) 'weightGrams': 'الوزن بالجرام (حتى 3 منازل عشرية)',
            if (!amountOk(_gross.text)) 'grossProceeds': 'أدخل مبلغاً صحيحاً',
            if (!amountOk(_fees.text, allowZero: true)) 'saleFees': 'أدخل مبلغاً صحيحاً',
          };
          if (invalid(found)) return;
          final body = {
            'date': isoDay(_on),
            'weightGrams': _weight.text.trim(),
            'grossProceeds': _gross.text.trim(),
            'saleFees': _fees.text.trim(),
            'walletId': _walletId,
          };
          final repos = Repos.of(context);
          final s = _s;
          submit(
            () => s == null ? repos.wealth.sellGold({...body, 'sourcePurchaseId': widget.piece!.id}) : repos.wealth.updateGoldSale(s.id, body),
            s == null ? 'تم تسجيل البيع' : 'تم حفظ التعديل',
          );
        },
        children: [
          if (_s == null)
            Text(context.t('من قطعة {0} — المتبقي {1} جم', [purityLabel(context, widget.metal, widget.piece!.karat), widget.piece!.remainingGrams]), style: TextStyle(color: context.palette.textMuted))
          else
            Text(context.t('بيع {0} — من نفس القطعة؛ الوزن لا يزيد على المتبقي منها', [purityLabel(context, widget.metal, _s.karat)]), style: TextStyle(color: context.palette.textMuted)),
          FormSection(child: MallyTextField(label: context.t('الوزن المباع (جرام)'), controller: _weight, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('weightGrams'), onChanged: (_) => touch())),
          FormSection(child: MoneyField(label: context.t('إجمالي البيع'), controller: _gross, error: err('grossProceeds'), onChanged: (_) => touch())),
          FormSection(child: MoneyField(label: context.t('الخصومات والرسوم'), controller: _fees, error: err('saleFees'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('التاريخ'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: WalletChoice(label: context.t('يدخل صافي البيع في محفظة (اختياري)'), wallets: _wallets, value: _walletId, noneLabel: 'بدون محفظة', onChanged: (v) => setState(() => _walletId = v))),
          FormSection(child: Notice(text: context.t('الربح المحقق = صافي البيع − تكلفة الوزن المباع من القطعة. البيع ليس دخلاً: يعود المال من الذهب إلى المحفظة.'))),
        ],
      );
}

class GoldPriceFormScreen extends StatefulWidget {
  const GoldPriceFormScreen({super.key, required this.metal, this.karat});

  final String metal;
  final int? karat;

  @override
  State<GoldPriceFormScreen> createState() => _GoldPriceFormScreenState();
}

class _GoldPriceFormScreenState extends State<GoldPriceFormScreen> with FormStateKit {
  final _buy = TextEditingController();
  final _sell = TextEditingController();
  late int _karat = widget.karat ?? (widget.metal == 'gold' ? 21 : 999);
  DateTime _on = today();

  @override
  void dispose() {
    _buy.dispose();
    _sell.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تسجيل سعر'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (!amountOk(_buy.text)) 'buyPricePerGram': 'أدخل مبلغاً صحيحاً', if (!amountOk(_sell.text)) 'sellPricePerGram': 'أدخل مبلغاً صحيحاً'})) return;
          submit(() => Repos.of(context).wealth.setGoldPrice({'date': isoDay(_on), 'metal': widget.metal, 'karat': _karat, 'buyPricePerGram': _buy.text.trim(), 'sellPricePerGram': _sell.text.trim()}), 'تم حفظ السعر');
        },
        children: [
          ChoiceGroup(label: context.t(widget.metal == 'gold' ? 'العيار' : 'الدمغة'), children: [
            for (final k in widget.metal == 'gold' ? goldKarats : silverFineness) ChoicePill(label: '$k', selected: _karat == k, onTap: () => setState(() => _karat = k)),
          ]),
          FormSection(child: MoneyField(label: context.t('سعر الشراء للجرام'), controller: _buy, error: err('buyPricePerGram'), onChanged: (_) => touch())),
          FormSection(child: MoneyField(label: context.t('سعر البيع للجرام'), controller: _sell, error: err('sellPricePerGram'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('التاريخ'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: Notice(text: context.t('سعر البيع هو ما تُقيَّم به قطعك (ما ستحصل عليه لو بعت اليوم).'))),
        ],
      );
}
