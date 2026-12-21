import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../installments/installments_screen.dart' show openPlan;

Future<void> openStatement(BuildContext context, {required int cardId, required int statementId, required String currency}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StatementScreen(cardId: cardId, statementId: statementId, currency: currency)));

const _statementStatus = {'paid': 'مسدد', 'partial': 'مسدد جزئياً', 'overdue': 'متأخر', 'due': 'مستحق', 'upcoming': 'قادم', 'open': 'مفتوح'};
const _creditKinds = {'purchase_deleted': 'حذف شراء', 'plan_cancelled': 'إلغاء خطة', 'down_payment_undone': 'تراجع عن مقدم'};

/// One card statement (web CreditCardDetailPage's statement view): its period,
/// balance and what is paid and left; the charges on it, the installments billed
/// on it, and what was credited after it closed.
class StatementScreen extends StatefulWidget {
  const StatementScreen({super.key, required this.cardId, required this.statementId, required this.currency});

  final int cardId;
  final int statementId;
  final String currency;

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  Json? _s;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final s = await Repos.of(context).cards.statement(widget.cardId, widget.statementId);
      if (mounted) setState(() => _s = s);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = _s;
    final c = widget.currency;
    Money m(Json j, String k) => j[k] == null ? Money.zero : Money.parse('${j[k]}');
    Widget fact(String label, Widget v) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Text(context.t(label), style: TextStyle(fontSize: 13.5, color: p.textMuted)), const Spacer(), DefaultTextStyle.merge(style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text), child: v)]));
    Widget heading(String text) => Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 8), child: Text(context.t(text), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)));
    Widget rows(List<Widget> items) => GlassSurface(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (var i = 0; i < items.length; i++) ...[if (i > 0) Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider), items[i]],
          ]),
        );
    Widget row({required String title, required String subtitle, required Money amount, VoidCallback? onTap, bool credit = false}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted)),
                ]),
              ),
              MoneyText(amount, currency: c, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: credit ? p.income : p.textStrong)),
            ]),
          ),
        );
    final items = [for (final i in (s?['items'] as List? ?? const [])) i as Json];
    final installments = [for (final i in (s?['installments'] as List? ?? const [])) i as Json];
    final credits = [for (final i in (s?['credits'] as List? ?? const [])) i as Json];
    return Scaffold(
      appBar: AppBar(backgroundColor: p.background, surfaceTintColor: Colors.transparent, title: Text(context.t('كشف الحساب'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
      body: AmbientBackground(
        child: s == null
            ? Center(child: _error == null ? const CircularProgressIndicator(strokeWidth: 2.6) : Padding(padding: const EdgeInsets.all(20), child: StateMessage(icon: LucideIcons.fileX, tone: StateTone.error, title: context.t(_error!))))
            : RefreshIndicator(
                onRefresh: _load,
                color: p.brandText,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
                  children: [
                    GlassSurface(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      child: Column(children: [
                        fact('الفترة', Text('${context.shortDate(DateTime.parse('${s['periodStart']}'))} – ${context.shortDate(DateTime.parse('${s['periodEnd']}'))}')),
                        fact('تاريخ الاستحقاق', Text(context.longDate(DateTime.parse('${s['dueDate']}')))),
                        fact('الحالة', Text(context.t(_statementStatus['${s['status']}'] ?? '${s['status']}'))),
                        fact('رصيد الكشف', MoneyText(m(s, 'balance'), currency: c)),
                        if (s['minimumPayment'] != null) fact('الحد الأدنى للسداد', MoneyText(m(s, 'minimumPayment'), currency: c)),
                        if (m(s, 'credited').isPositive) fact('خصومات بعد الإغلاق', MoneyText(m(s, 'credited'), currency: c)),
                        fact('المدفوع', MoneyText(m(s, 'paid'), currency: c)),
                        fact('المتبقي', MoneyText(m(s, 'remaining'), currency: c, style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
                      ]),
                    ),
                    heading('المشتريات والرسوم'),
                    if (items.isEmpty)
                      GlassSurface(child: StateMessage(icon: LucideIcons.inbox, title: context.t('لا توجد مشتريات على هذا الكشف')))
                    else
                      rows([
                        for (final i in items)
                          row(
                            title: '${i['description'] ?? i['categoryName'] ?? context.t('شراء')}',
                            subtitle: [context.shortDate(DateTime.parse('${i['date']}')), if (i['categoryName'] != null) '${i['categoryName']}'].join(' · '),
                            amount: m(i, 'amount'),
                            onTap: i['installmentPlanId'] == null ? null : () => openPlan(context, i['installmentPlanId'] as int),
                          ),
                      ]),
                    if (installments.isNotEmpty) ...[
                      heading('أقساط على هذا الكشف'),
                      rows([
                        for (final i in installments)
                          row(
                            title: '${i['description']}',
                            subtitle: i['kind'] == 'down_payment' ? context.t('المقدم') : i['kind'] == 'settlement' ? context.t('سداد مبكر') : context.t('القسط {0} من {1}', [i['number'], i['count']]),
                            amount: m(i, 'amount'),
                            onTap: () => openPlan(context, i['planId'] as int),
                          ),
                      ]),
                    ],
                    if (credits.isNotEmpty) ...[
                      heading('خصومات بعد الإغلاق'),
                      rows([
                        for (final i in credits) row(title: '${i['description']}', subtitle: context.t(_creditKinds['${i['kind']}'] ?? ''), amount: m(i, 'amount'), credit: true),
                      ]),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}
