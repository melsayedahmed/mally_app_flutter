import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/search/search_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';

IconData searchTypeIcon(String type) => switch (type) {
      'income' => LucideIcons.trendingUp,
      'expense' => LucideIcons.receipt,
      'transfer' => LucideIcons.arrowLeftRight,
      'wallet' => LucideIcons.wallet,
      'certificate' => LucideIcons.scrollText,
      'installment' => LucideIcons.calendarClock,
      'association' => LucideIcons.users,
      'loan' => LucideIcons.handCoins,
      'debt' => LucideIcons.landmark,
      'gold' => LucideIcons.coins,
      'card' => LucideIcons.creditCard,
      'recurring' => LucideIcons.repeat,
      'asset' => LucideIcons.house,
      'portfolio' => LucideIcons.chartCandlestick,
      _ => LucideIcons.briefcase,
    };

/// Global search (web SearchDialog): one box for every record the account
/// has; the server searches only this account's rows and matches Arabic
/// loosely. Results are grouped by kind; each opens where the app shows it.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<SearchHit>? _hits;
  String? _error;
  bool _loading = false;
  int _request = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed(String text) {
    _debounce?.cancel();
    final q = text.trim();
    if (q.length < searchMinLength) {
      _request++;
      return setState(() {
        _hits = null;
        _error = null;
        _loading = false;
      });
    }
    setState(() => _loading = true);
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    final request = ++_request;
    try {
      final hits = await Repos.of(context).search.search(q);
      if (!mounted || request != _request) return;
      setState(() {
        _hits = hits;
        _error = null;
        _loading = false;
      });
    } on SearchFailure catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: AmbientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                child: Row(
                  children: [
                    IconButton(tooltip: context.t('رجوع'), onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Directionality.of(context) == TextDirection.rtl ? LucideIcons.arrowRight : LucideIcons.arrowLeft, color: p.text)),
                    Expanded(
                      child: Container(
                        height: 48,
                        padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
                        decoration: BoxDecoration(color: p.isDark ? const Color(0x0DFFFFFF) : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.isDark ? MallyColors.brand400 : MallyColors.brand500, width: 1.5)),
                        child: Row(
                          children: [
                            Icon(LucideIcons.search, size: 18, color: p.brandText),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _query,
                                autofocus: true,
                                onChanged: _changed,
                                textInputAction: TextInputAction.search,
                                style: TextStyle(fontSize: 15, color: p.textStrong),
                                decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: context.t('ابحث في كل سجلاتك'), hintStyle: TextStyle(fontSize: 14, color: p.textFaint)),
                              ),
                            ),
                            if (_query.text.isNotEmpty)
                              Pressable(
                                onTap: () {
                                  _query.clear();
                                  _changed('');
                                },
                                semanticLabel: context.t('مسح البحث'),
                                child: SizedBox.square(dimension: 40, child: Icon(LucideIcons.x, size: 17, color: p.textMuted)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_loading) LinearProgressIndicator(minHeight: 2, color: p.brandText, backgroundColor: Colors.transparent),
              Expanded(child: _results(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _results(BuildContext context) {
    final p = context.palette;
    if (_error != null) return Padding(padding: const EdgeInsets.all(16), child: StateMessage(icon: LucideIcons.searchX, tone: StateTone.error, title: context.t(_error!)));
    final hits = _hits;
    if (hits == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const SizedBox(height: 24),
          Icon(LucideIcons.search, size: 36, color: p.textFaint),
          const SizedBox(height: 12),
          Text(context.t('ابحث بالاسم أو الوصف أو المبلغ في العمليات والمحافظ والجمعيات والسلف والبطاقات وغيرها.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.7, color: p.textMuted)),
        ]),
      );
    }
    if (hits.isEmpty) return Padding(padding: const EdgeInsets.all(16), child: StateMessage(icon: LucideIcons.searchX, title: context.t('لا توجد نتائج'), description: context.t('جرّب كلمة أخرى أو جزءاً من الاسم.')));
    final groups = <String, List<SearchHit>>{};
    for (final h in hits) {
      groups.putIfAbsent(h.type, () => []).add(h);
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        for (final e in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
            child: Semantics(header: true, child: Text('${context.t(searchTypeLabels[e.key] ?? e.key)} · ${e.value.length}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textMuted))),
          ),
          GlassSurface(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (var i = 0; i < e.value.length; i++) ...[
                if (i > 0) Padding(padding: const EdgeInsetsDirectional.only(start: 62), child: Divider(height: 1, thickness: 1, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider)),
                _HitRow(hit: e.value[i], onTap: () => openSearchHit(context, e.value[i])),
              ],
            ]),
          ),
        ],
      ],
    );
  }
}

class _HitRow extends StatelessWidget {
  const _HitRow({required this.hit, required this.onTap});

  final SearchHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final h = hit;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(width: 36, height: 36, decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(12)), child: Icon(searchTypeIcon(h.type), size: 18, color: p.textMuted)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(h.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
                    if (h.subtitle != null || h.date != null)
                      Text([?h.subtitle, if (h.date != null) context.shortDate(h.date!)].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted)),
                  ],
                ),
              ),
              if (h.amount != null) ...[const SizedBox(width: 8), MoneyText(h.amount!, currency: h.currency ?? 'EGP', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text))],
            ],
          ),
        ),
      ),
    );
  }
}
