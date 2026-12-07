import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../data/wallets/wallets_repository.dart' show WriteFailure;
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/surfaces.dart';
import '../payday/payday_forms.dart' show PickDate;
import '../planning/common.dart';
import '../wealth/kit.dart' show EmptyCard, runAction;
import 'extras_kit.dart';

// «اللغة والعملات» (web Settings → اللغة والعملات): the interface language (saved with the
// account), the account's currency (it can change only before any amount is recorded), and
// the exchange rates you enter yourself.

/// One currency of the ISO 4217 catalog (assets/currencies.json).
class CurrencyEntry {
  const CurrencyEntry({required this.code, required this.ar, required this.en, required this.symAr, required this.symEn, required this.digits, this.block});

  factory CurrencyEntry.fromJson(Json j) =>
      CurrencyEntry(code: j.text('code'), ar: j.text('ar'), en: j.text('en'), symAr: j.text('symAr'), symEn: j.text('symEn'), digits: j.intOr('digits', 2), block: j['block'] as String?);

  final String code;
  final String ar;
  final String en;
  final String symAr;
  final String symEn;
  final int digits;

  /// Why it can't be the account currency: `not_circulating`, `digits`, or null.
  final String? block;

  String name(BuildContext context) => context.isEnglish ? en : ar;

  String symbol(BuildContext context) => context.isEnglish ? symEn : symAr;
}

List<CurrencyEntry>? _catalog;

Future<List<CurrencyEntry>> currencyCatalog(AssetBundle bundle) async {
  return _catalog ??= [for (final e in jsonDecode(await bundle.loadString('assets/currencies.json')) as List) CurrencyEntry.fromJson(e as Json)];
}

class LanguageCurrencyScreen extends StatelessWidget {
  const LanguageCurrencyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return PlanningScaffold(
      title: context.t('اللغة والعملات'),
      body: ServerView<(Json, List<CurrencyEntry>)>(
        load: () async {
          final bundle = DefaultAssetBundle.of(context);
          return (await repo.settings(), await currencyCatalog(bundle));
        },
        builder: (context, data, _) {
          final (settings, catalog) = data;
          return ListView(padding: const EdgeInsets.all(16), children: [
            const _LanguageCard(),
            const SizedBox(height: 14),
            _CurrencyCard(settings: settings, catalog: catalog),
            const SizedBox(height: 14),
            NavRowCard(
              icon: LucideIcons.arrowLeftRight,
              title: context.t('أسعار الصرف'),
              hint: context.t('أسعار تُدخلها بنفسك لتحويلاتك بين عملتين'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ExchangeRatesScreen())),
            ),
          ]);
        },
      ),
    );
  }
}

/// A single tappable row in its own card.
class NavRowCard extends StatelessWidget {
  const NavRowCard({super.key, required this.icon, required this.title, required this.onTap, this.hint});

  final IconData icon;
  final String title;
  final String? hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GlassSurface(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            IconTile(icon: icon, background: p.brandSoft, foreground: p.brandText, size: 38, iconSize: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong)),
                if (hint != null) Text(hint!, style: TextStyle(fontSize: 12, color: p.textMuted)),
              ]),
            ),
            DirectionalIcon(LucideIcons.chevronRight, size: 18, color: p.textFaint),
          ]),
        ),
      ),
    );
  }
}

class _LanguageCard extends StatefulWidget {
  const _LanguageCard();

  @override
  State<_LanguageCard> createState() => _LanguageCardState();
}

class _LanguageCardState extends State<_LanguageCard> {
  bool _saving = false;

  Future<void> _choose(String language) async {
    final settings = SettingsScope.of(context);
    if (settings.locale.value.languageCode == language || _saving) return;
    final repos = Repos.of(context);
    setState(() => _saving = true);
    try {
      // Saved with the account first (like the website), then the app switches.
      await repos.parity.extras.saveSettings({'language': language});
      settings.locale.value = Locale(language);
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final current = Localizations.localeOf(context).languageCode;
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(LucideIcons.languages, size: 18, color: p.brandText),
          const SizedBox(width: 8),
          Text(context.t('لغة الواجهة'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
        ]),
        const SizedBox(height: 4),
        Text(context.t('تُحفظ مع حسابك وعلى هذا الجهاز، وتتغير الواجهة كلها مرة واحدة.'), style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted)),
        const SizedBox(height: 12),
        for (final (code, label, sub) in const [('ar', 'العربية', 'من اليمين لليسار'), ('en', 'English', 'Left to right')])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _choose(code),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: current == code ? p.brandText : p.divider, width: current == code ? 1.6 : 1),
                  color: current == code ? p.brandSoft : null,
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong)),
                      Text(sub, style: TextStyle(fontSize: 12, color: p.textMuted)),
                    ]),
                  ),
                  if (current == code) Icon(LucideIcons.circleCheck, size: 20, color: p.brandText),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

class _CurrencyCard extends StatelessWidget {
  const _CurrencyCard({required this.settings, required this.catalog});

  final Json settings;
  final List<CurrencyEntry> catalog;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final code = settings.text('currencyCode', 'EGP');
    final lock = settings['currencyLock'] as String?;
    final current = catalog.where((c) => c.code == code).firstOrNull;
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(LucideIcons.coins, size: 18, color: p.brandText),
          const SizedBox(width: 8),
          Text(context.t('عملة الحساب'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
        ]),
        const SizedBox(height: 4),
        Text(
          context.t('العملة الأساسية لحسابك: المحافظ الجديدة والذهب والشهادات والسلف والميزانيات بها. يمكن أن تكون لكل محفظة أو بطاقة عملتها (مثل الدولار) من نموذج المحفظة. لا تُحوَّل المبالغ أبداً.'),
          style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Container(
              constraints: const BoxConstraints(minWidth: 44),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(color: p.brandSoft, borderRadius: BorderRadius.circular(10)),
              child: Text(current?.symbol(context) ?? code, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: p.brandText)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(current == null ? code : '${current.name(context)} ($code)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.textStrong)),
                Text(context.t('العملة الحالية للحساب'), style: TextStyle(fontSize: 12, color: p.textMuted)),
              ]),
            ),
            if (lock != null) DotBadge(label: context.t('مقفلة'), background: p.neutralSoft, foreground: p.textMuted),
          ]),
        ),
        const SizedBox(height: 10),
        if (lock != null)
          Text(
            context.t(lock == 'stocks'
                ? 'لا يمكن تغيير عملة الحساب ولديه محافظ في البورصة المصرية (بالجنيه المصري).'
                : 'لا يمكن تغيير عملة حساب فيه مبالغ مسجلة: كل مبلغ محفوظ بعملة الحساب الحالية، وتغييرها سيغيّر معنى كل المبالغ دون تحويل. العملة تُختار لحساب جديد قبل تسجيل أي مبلغ.'),
            style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted),
          )
        else ...[
          Text(context.t('اختر عملة الحساب قبل تسجيل أي مبلغ. بعد تسجيل المبالغ تُقفل العملة حتى لا يتغير معنى أي رقم.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(LucideIcons.search, size: 16),
            label: Text(context.t('تغيير عملة الحساب')),
            onPressed: () async {
              final picked = await showModalBottomSheet<String>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _CurrencyPicker(catalog: catalog, current: code),
              );
              if (picked == null || picked == code || !context.mounted) return;
              await runAction(context, () => Repos.of(context).parity.extras.saveSettings({'currencyCode': picked}), 'تم الحفظ');
            },
          ),
        ],
      ]),
    );
  }
}

class _CurrencyPicker extends StatefulWidget {
  const _CurrencyPicker({required this.catalog, required this.current});

  final List<CurrencyEntry> catalog;
  final String current;

  @override
  State<_CurrencyPicker> createState() => _CurrencyPickerState();
}

class _CurrencyPickerState extends State<_CurrencyPicker> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final q = _q.text.trim().toLowerCase();
    final list = [
      for (final c in widget.catalog)
        if (q.isEmpty || c.code.toLowerCase().contains(q) || c.ar.contains(q) || c.en.toLowerCase().contains(q) || c.symAr == q || c.symEn.toLowerCase() == q) c,
    ];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(children: [
          MallyTextField(label: context.t('ابحث عن عملة'), controller: _q, icon: LucideIcons.search, hint: context.t('ابحث بالاسم أو الرمز (EGP، USD، دولار…)'), onChanged: (_) => setState(() {})),
          const SizedBox(height: 10),
          Expanded(
            child: list.isEmpty
                ? Center(child: Text(context.t('لا توجد نتائج'), style: TextStyle(color: p.textMuted)))
                : ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: p.divider),
                    itemBuilder: (context, i) {
                      final c = list[i];
                      final reason = c.block == 'digits' ? context.t('{0} خانات عشرية — الحساب يحفظ خانتين', [c.digits]) : c.block != null ? context.t('ليست عملة متداولة') : null;
                      return ListTile(
                        enabled: reason == null,
                        selected: c.code == widget.current,
                        title: Text('${c.name(context)} (${c.code})'),
                        subtitle: reason == null ? Text(c.symbol(context)) : Text(reason),
                        trailing: c.code == widget.current ? Icon(LucideIcons.check, color: p.brandText) : null,
                        onTap: () => Navigator.pop(context, c.code),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- exchange rates

const _pairPriority = ['EUR', 'GBP', 'AUD', 'NZD', 'USD', 'CAD', 'CHF'];

/// The shared ratePair(): which of two currencies is the base of their rate.
(String, String) ratePair(String a, String b, String account) {
  final ia = _pairPriority.indexOf(a);
  final ib = _pairPriority.indexOf(b);
  final aFirst = ia != -1 || ib != -1 ? ia != -1 && (ib == -1 || ia < ib) : (account == b ? true : (account == a ? false : a.compareTo(b) < 0));
  return aFirst ? (a, b) : (b, a);
}

/// «أسعار الصرف»: per currency pair, the rate in effect today and the history of the rates you entered.
class ExchangeRatesScreen extends StatelessWidget {
  const ExchangeRatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return PlanningScaffold(
      title: context.t('أسعار الصرف'),
      body: ServerView<(List<Json>, String)>(
        load: () async {
          final r = await Future.wait([repo.exchangeRates(), repo.currencies()]);
          return (r[0] as List<Json>, (r[1] as Json).text('account', 'EGP'));
        },
        builder: (context, data, _) {
          final (entries, account) = data;
          final p = context.palette;
          final codes = [account, for (final c in const ['EGP', 'USD']) if (c != account) c];
          final pairs = <String, (String, String)>{};
          for (var i = 0; i < codes.length; i++) {
            for (var j = i + 1; j < codes.length; j++) {
              final pair = ratePair(codes[i], codes[j], account);
              pairs['${pair.$1}/${pair.$2}'] = pair;
            }
          }
          for (final e in entries) {
            pairs['${e.text('baseCurrency')}/${e.text('quoteCurrency')}'] = (e.text('baseCurrency'), e.text('quoteCurrency'));
          }
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(
              context.t('أسعار تُدخلها بنفسك، ويُحتفظ بكل سعر في السجل بتاريخه. لا يُطبق أي سعر تلقائياً: تختاره عند التحويل بين محفظتين بعملتين مختلفتين أو للعرض الموحد في التقارير، وكل تحويل يحتفظ بالسعر الذي طُبق عليه.'),
              style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted),
            ),
            const SizedBox(height: 12),
            if (pairs.isEmpty)
              EmptyCard(icon: LucideIcons.arrowLeftRight, title: context.t('حسابك بعملة واحدة'), text: context.t('أضف محفظة بعملة أخرى لتحتاج إلى سعر صرف.'))
            else
              for (final pair in pairs.values) ...[
                _PairCard(base: pair.$1, quote: pair.$2, entries: [for (final e in entries) if (e.text('baseCurrency') == pair.$1 && e.text('quoteCurrency') == pair.$2) e]),
                const SizedBox(height: 12),
              ],
          ]);
        },
      ),
    );
  }
}

class _PairCard extends StatelessWidget {
  const _PairCard({required this.base, required this.quote, required this.entries});

  final String base;
  final String quote;
  final List<Json> entries;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final today = isoDay(DateTime.now());
    // The rate in effect today: the latest effective date not after today.
    final sorted = [...entries]..sort((a, b) => b.text('effectiveDate').compareTo(a.text('effectiveDate')));
    final current = sorted.where((e) => e.text('effectiveDate').compareTo(today) <= 0).firstOrNull;
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$base/$quote', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong)),
              Text(context.t('1 {0} = كم {1}', [base, quote]), style: TextStyle(fontSize: 12, color: p.textMuted)),
            ]),
          ),
          TextButton.icon(
            icon: const Icon(LucideIcons.plus, size: 16),
            label: Text(context.t('إضافة سعر')),
            onPressed: () => openExtraForm(context, RateFormScreen(base: base, quote: quote)),
          ),
        ]),
        const SizedBox(height: 10),
        if (current != null)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.brandSoft, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('الساري اليوم — من {0}', [context.longDate(dayOf(current['effectiveDate'])!)]), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.brandText)),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: _RateValue(label: context.t('سعر شراء البنك'), value: current.text('buyRate'))),
                Expanded(child: _RateValue(label: context.t('سعر بيع البنك'), value: current.text('sellRate'))),
                Expanded(child: _RateValue(label: context.t('السعر المرجعي'), value: current['midRate'] as String? ?? '—')),
              ]),
            ]),
          )
        else
          Text(
            entries.isNotEmpty ? context.t('لا يوجد سعر ساري اليوم (كل الأسعار المسجلة تبدأ بعد اليوم).') : context.t('لا يوجد سعر بعد. التحويل بين {0} و{1} يطلب السعر في كل مرة حتى تضيفه هنا.', [base, quote]),
            style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted),
          ),
        for (final e in sorted) ...[
          Divider(height: 18, color: p.divider),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(context.longDate(dayOf(e['effectiveDate'])!), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
                  if (identical(e, current)) ...[const SizedBox(width: 6), DotBadge(label: context.t('الساري'), background: p.brandSoft, foreground: p.brandText, height: 20, fontSize: 10.5)],
                ]),
                const SizedBox(height: 2),
                Text(
                  '${context.t('شراء {0} · بيع {1}', [e.text('buyRate'), e.text('sellRate')])}${e['midRate'] == null ? '' : context.t(' · مرجعي {0}', [e.text('midRate')])}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
                if (e.intOr('usageCount') > 0) Text(context.t('مطبق على {0} تحويل', [e.intOr('usageCount')]), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
              ]),
            ),
            IconButton(tooltip: context.t('تعديل'), icon: Icon(LucideIcons.pencil, size: 16, color: p.textMuted), onPressed: () => openExtraForm(context, RateFormScreen(base: base, quote: quote, entry: e))),
            if (e.intOr('usageCount') == 0)
              IconButton(
                tooltip: context.t('حذف'),
                icon: Icon(LucideIcons.trash2, size: 16, color: p.expense),
                onPressed: () async {
                  final message = context.t('سيُحذف سعر {0} بتاريخ {1} من السجل.', ['$base/$quote', context.longDate(dayOf(e['effectiveDate'])!)]);
                  if (!await confirmAction(context, title: context.t('حذف السعر'), message: message, confirmLabel: context.t('حذف'))) return;
                  if (context.mounted) await runAction(context, () => Repos.of(context).parity.extras.deleteRate(e.intOr('id')), 'تم حذف السعر');
                },
              ),
          ]),
        ],
      ]),
    );
  }
}

class _RateValue extends StatelessWidget {
  const _RateValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 11, color: p.textMuted)),
      Text(value, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
    ]);
  }
}

/// A rate (web RateFormModal): effective date, the bank's buying and selling rates, an optional reference rate.
class RateFormScreen extends StatefulWidget {
  const RateFormScreen({super.key, required this.base, required this.quote, this.entry});

  final String base;
  final String quote;
  final Json? entry;

  @override
  State<RateFormScreen> createState() => _RateFormScreenState();
}

class _RateFormScreenState extends State<RateFormScreen> with FormSaving {
  late final Json? _e = widget.entry;
  late DateTime _date = dayOf(_e?['effectiveDate']) ?? DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  late final _buy = TextEditingController(text: _e?.text('buyRate') ?? '');
  late final _sell = TextEditingController(text: _e?.text('sellRate') ?? '');
  late final _mid = TextEditingController(text: _e?['midRate'] as String? ?? '');
  late final _notes = TextEditingController(text: _e?['notes'] as String? ?? '');

  static final _rate = RegExp(r'^\d{1,12}(\.\d{1,6})?$');

  @override
  void dispose() {
    _buy.dispose();
    _sell.dispose();
    _mid.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final buy = _buy.text.trim();
    final sell = _sell.text.trim();
    final mid = _mid.text.trim();
    final local = <String, String>{
      if (!_rate.hasMatch(buy) || double.parse(buy.isEmpty ? '0' : buy) <= 0) 'buyRate': 'سعر غير صالح',
      if (!_rate.hasMatch(sell) || double.parse(sell.isEmpty ? '0' : sell) <= 0) 'sellRate': 'سعر غير صالح',
      if (mid.isNotEmpty && !_rate.hasMatch(mid)) 'midRate': 'سعر غير صالح',
    };
    final body = <String, Object?>{
      if (_e == null) ...{'baseCurrency': widget.base, 'quoteCurrency': widget.quote},
      'effectiveDate': isoDay(_date),
      'buyRate': buy,
      'sellRate': sell,
      'midRate': mid.isEmpty ? null : mid,
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    };
    final repo = Repos.of(context).parity.extras;
    // The server compares the rates exactly (buy ≤ sell); the app only checks their shape.
    submit(() => repo.saveRate(_e?.intOr('id'), body), _e == null ? 'تمت إضافة سعر الصرف' : 'تم حفظ سعر الصرف', local: local);
  }

  Widget _field(TextEditingController c, String key, String label, String hint) => FormSection(
        child: MallyTextField(
          label: context.t(label),
          controller: c,
          ltr: true,
          hint: hint,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          error: err(key),
          onChanged: (_) => touch(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final pair = '${widget.base}/${widget.quote}';
    final p = context.palette;
    return FormPage(
      title: _e == null ? context.t('سعر جديد لـ {0}', [pair]) : context.t('تعديل سعر {0}', [pair]),
      saveLabel: context.t(_e == null ? 'إضافة السعر' : 'حفظ التعديلات'),
      phase: phase,
      dirty: dirty,
      formError: formMessage,
      onSave: _save,
      children: [
        Text(context.t('1 {0} = كم {1}. السعر يُستخدم فقط عندما تختاره، والتحويلات المسجلة تحتفظ بالسعر الذي طُبق عليها.', [widget.base, widget.quote]), style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted)),
        FormSection(child: PickDate(label: context.t('ساري من تاريخ'), value: _date, error: err('effectiveDate'), onChanged: (d) => setState(() => _date = d))),
        _field(_buy, 'buyRate', 'سعر شراء البنك', context.t('ما يدفعه البنك مقابل 1 {0} (عند بيعك له)', [widget.base])),
        _field(_sell, 'sellRate', 'سعر بيع البنك', context.t('ما يطلبه البنك مقابل 1 {0} (عند شرائك له)', [widget.base])),
        _field(_mid, 'midRate', 'السعر المرجعي (اختياري)', context.t('سعر السوق أو البنك المركزي — للعرض الموحد مثلاً')),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 2, maxLength: 300, hint: context.t('مثال: أسعار البنك الأهلي'), error: err('notes'), onChanged: (_) => touch())),
        if ((_e?.intOr('usageCount') ?? 0) > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(context.t('طُبق هذا السعر على {0} تحويل؛ تعديله لا يغيّر تلك التحويلات — كل تحويل يحتفظ بالسعر والمبلغين كما سُجلوا.', [_e!.intOr('usageCount')]), style: TextStyle(fontSize: 12, height: 1.5, color: p.warning)),
          ),
      ],
    );
  }
}
