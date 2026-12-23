import 'dart:convert';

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
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/surfaces.dart';
import '../planning/common.dart';
import '../wealth/kit.dart' show runAction;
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
  const LanguageCurrencyScreen({super.key, this.language = true});

  /// The language card too (the website's preferences page); «العملات وأسعار الصرف» in the settings leaves it out —
  /// the language is the settings' own row there.
  final bool language;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return PlanningScaffold(
      title: context.t(language ? 'اللغة والعملات' : 'العملات وأسعار الصرف'),
      body: ServerView<(Json, List<CurrencyEntry>)>(
        load: () async {
          final bundle = DefaultAssetBundle.of(context);
          return (await repo.settings(), await currencyCatalog(bundle));
        },
        builder: (context, data, _) {
          final (settings, catalog) = data;
          return ListView(padding: const EdgeInsets.all(16), children: [
            if (language) ...[
              const _LanguageCard(),
              const SizedBox(height: 14),
            ],
            _CurrencyCard(settings: settings, catalog: catalog),
            const SizedBox(height: 14),
            NavRowCard(
              icon: LucideIcons.arrowLeftRight,
              title: context.t('أسعار الصرف'),
              hint: context.t('بتتحدّث تلقائياً مرتين في اليوم'),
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

/// «أسعار الصرف» (server 0143): the automatic rates — fetched at 9:00 and 21:00 Cairo time from free public rate
/// services (the market's mid rate). Nothing is typed here any more: every operation in two currencies starts from
/// the rate in effect and asks to confirm or change it. One line per currency against the account's: today's rate,
/// its source and its day; «آخر تحديث» says when they were fetched.
class ExchangeRatesScreen extends StatelessWidget {
  const ExchangeRatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return PlanningScaffold(
      title: context.t('أسعار الصرف'),
      body: ServerView<(List<Json>, String, List<String>)>(
        load: () async {
          final r = await Future.wait([repo.exchangeRates(), repo.currencies()]);
          final c = r[1] as Json;
          return (r[0] as List<Json>, c.text('account', 'EGP'), [for (final x in (c['available'] as List? ?? const [])) x as String]);
        },
        builder: (context, data, _) {
          final (entries, account, available) = data;
          final p = context.palette;
          final today = isoDay(DateTime.now());
          final auto = [for (final e in entries) if (e['auto'] == true) e]..sort((a, b) => b.text('updatedAt').compareTo(a.text('updatedAt')));
          final updated = auto.isEmpty ? null : DateTime.tryParse(auto.first.text('updatedAt'))?.toLocal();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(
              context.t('بتتحدّث تلقائياً كل يوم الساعة 9 الصبح و9 بالليل من خدمات أسعار عامة. ده سعر السوق، فممكن يفرق شوية عن سعر بنكك — وفي كل عملية بعملة تانية بيظهرلك السعر تأكده أو تغيّره، والعملية بتحتفظ بالسعر اللي اتطبق عليها.'),
              style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted),
            ),
            const SizedBox(height: 12),
            GlassSurface(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Icon(LucideIcons.refreshCw, size: 17, color: p.brandText),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.t('الأسعار التلقائية'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))),
                ]),
                const SizedBox(height: 4),
                Text(
                  updated == null ? context.t('لسه ما اتجابتش أسعار — هتظهر بعد أول تحديث.') : context.t('آخر تحديث: {0}', [context.timestamp(updated)]),
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
                for (final code in available)
                  if (code != account) ...[
                    Divider(height: 18, color: p.divider),
                    Builder(builder: (context) {
                      final (base, quote) = ratePair(code, account, account);
                      final current = ([for (final e in entries) if (e.text('baseCurrency') == base && e.text('quoteCurrency') == quote && e.text('effectiveDate').compareTo(today) <= 0) e]
                            ..sort((a, b) => b.text('effectiveDate').compareTo(a.text('effectiveDate'))))
                          .firstOrNull;
                      final source = current == null ? '' : (current['auto'] == true ? current.text('notes').replaceFirst(RegExp(r'^تلقائي\s*—\s*'), '') : context.t('سعر أدخلته'));
                      return Row(children: [
                        Expanded(child: Text(context.t('1 {0} = كم {1}', [base, quote]), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text))),
                        if (current != null)
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text(current['midRate'] as String? ?? current.text('sellRate'), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                            Text('$source · ${context.longDate(dayOf(current['effectiveDate'])!)}', style: TextStyle(fontSize: 11, color: p.textFaint)),
                          ])
                        else
                          Text('—', style: TextStyle(color: p.textFaint)),
                      ]);
                    }),
                  ],
              ]),
            ),
          ]);
        },
      ),
    );
  }
}
