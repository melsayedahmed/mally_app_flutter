import 'package:mally_widgets/mally_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/dashboard/dashboard_models.dart';
import '../api/api_client.dart';
import '../api/json.dart';
import '../i18n/strings.dart';
import '../money/money.dart';

/// «فاضل كام»: what's left of the month's income and what that leaves for each day until payday (or the month's end).
class SpendToday {
  const SpendToday({required this.hasIncome, required this.left, required this.perDay, required this.daysLeft, required this.untilPayday, required this.spentPercent});

  /// No income recorded this month: nothing to divide.
  final bool hasIncome;

  /// Income − expenses this month (never below zero).
  final Money left;
  final Money perDay;

  /// Today included.
  final int daysLeft;
  final bool untilPayday;

  /// Expenses ÷ income × 100, 0–100.
  final int spentPercent;
}

SpendToday spendToday(DashboardData d, DateTime today) {
  final payday = d.upcoming.where((u) => u.kind == UpcomingKind.payday && u.daysUntil >= 0).firstOrNull;
  final lastDay = DateTime(today.year, today.month + 1, 0).day;
  final daysLeft = payday != null ? (payday.daysUntil < 1 ? 1 : payday.daysUntil) : lastDay - today.day + 1;
  final income = d.monthlyIncome.piasters;
  final spent = d.monthlyExpenses.piasters;
  final left = income - spent < 0 ? 0 : income - spent;
  return SpendToday(
    hasIncome: income > 0,
    left: Money.fromPiasters(left),
    perDay: Money.fromPiasters(left ~/ (daysLeft < 1 ? 1 : daysLeft)),
    daysLeft: daysLeft,
    untilPayday: payday != null,
    spentPercent: income > 0 ? (spent * 100 ~/ income).clamp(0, 100) : 0,
  );
}

/// Keeps the home-screen widgets up to date: the texts are written here in the app's language and sent to the
/// phone's widgets (packages/mally_widgets). Amounts are hidden there while the app lock or «إخفاء المبالغ» is on.
class HomeWidgetsSync {
  HomeWidgetsSync._();

  static String _money(BuildContext context, Money m, String currency) {
    final label = currency == 'EGP' ? context.t('ج.م') : currency;
    return context.isEnglish ? '$label ${m.formatAbs()}' : '${m.formatAbs()} $label';
  }

  /// «فاضل كام» from this month's dashboard.
  static Future<void> spend(BuildContext context, DashboardData d, {DateTime? now}) {
    final s = spendToday(d, now ?? DateTime.now());
    return MallyWidgets.updateSpend({
      'rtl': !context.isEnglish,
      'title': context.t('مالي'),
      'days': context.t(s.untilPayday ? 'فاضل {0} يوم للمرتب' : 'فاضل {0} يوم في الشهر', [s.daysLeft]),
      'caption': !s.hasIncome ? context.t('سجّل دخل الشهر عشان نحسب') : s.left.isZero ? context.t('صرفت دخل الشهر كله') : context.t('تقدر تصرف النهارده'),
      'amount': s.hasIncome ? _money(context, s.perDay, d.currency) : '—',
      'hasProgress': s.hasIncome,
      'progress': s.spentPercent,
      'progressLabel': s.hasIncome ? context.t('صرفت {0}% من دخل الشهر', [s.spentPercent]) : '',
      'hiddenText': context.t('الأرقام مخفية — افتح مالي'),
      'addLabel': context.t('+ مصروف'),
      'categories': [for (final c in d.topCategories.take(3)) {'id': c.id, 'label': c.name}],
    });
  }

  /// «عم فلوس»'s last comment (a notification of type uncle_money), or the empty state.
  static Future<void> uncle({required String? text, required DateTime? at, bool english = false}) {
    String t(String ar, String en) => english ? en : ar;
    return MallyWidgets.updateUncle({
      'rtl': !english,
      'title': t('عم فلوس', 'Uncle Money'),
      'text': text ?? '',
      'time': at == null ? '' : '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
      'hiddenText': t('تعليق جديد من عم فلوس — افتح مالي', 'A new comment from Uncle Money — open Mally'),
      'emptyText': t('لسه مفيش تعليق. شغّل تعليقات عم فلوس من المزيد ← الإعدادات.', 'No comment yet. Turn on Uncle Money’s comments in More → Settings.'),
    });
  }

  /// The latest «عم فلوس» notification from the server.
  static Future<void> uncleFromApi(ApiClient api, {bool english = false}) async {
    final j = await api.get('/notifications', query: {'limit': 30}) as Json;
    final last = j.list('items').where((n) => n['type'] == 'uncle_money').firstOrNull;
    await uncle(text: last?['message'] as String?, at: last == null ? null : DateTime.tryParse(last['createdAt'] as String? ?? '')?.toLocal(), english: english);
  }
}
