import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n/strings.dart';
import '../core/motion/motion.dart';
import '../core/period/period.dart';
import '../core/theme/palette.dart';
import '../core/theme/tokens.dart';
import '../data/search/search_repository.dart';
import '../data/transactions/transaction_models.dart';
import '../features/transactions/widgets/details_sheet.dart';
import '../features/transactions/widgets/transfer_sheet.dart';
import '../features/wallets/wallet_detail_screen.dart';
import '../ui/motion/pressable.dart';
import '../ui/shell/bottom_nav.dart';
import '../ui/widgets/feedback.dart';
import 'mally_app.dart';
import 'routes.dart';

/// What the signed-in shell offers any screen inside it: switching tabs, the
/// shared month, the unread notifications count, «العمليات» and the screens of
/// the header (notifications, search) — without passing callbacks down every widget.
class ShellNavigation extends InheritedWidget {
  const ShellNavigation({
    super.key,
    required this.select,
    required this.period,
    required this.unread,
    required this.openTransactions,
    required this.openNotifications,
    required this.openSearch,
    required super.child,
  });

  final ValueChanged<MobileTab> select;
  final SelectedPeriod period;
  final ValueListenable<int> unread;

  /// «العمليات» over the tabs, on the shared month.
  final VoidCallback openTransactions;
  final VoidCallback openNotifications;
  final VoidCallback openSearch;

  static ShellNavigation? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<ShellNavigation>();

  /// The signed-in shell's ways for the pages opened over its tabs: those are beside the shell, not inside it, so
  /// [maybeOf] finds nothing there and a link to a tab would do nothing. Set by the shell while it is there; its
  /// [select] closes those pages first.
  static ShellNavigation? overTabs;

  /// The shell's ways from anywhere: inside it, or on a page over its tabs.
  static ShellNavigation? reach(BuildContext context) => maybeOf(context) ?? overTabs;

  /// The same ways around a page of its own.
  ShellNavigation around(Widget page) =>
      ShellNavigation(select: select, period: period, unread: unread, openTransactions: openTransactions, openNotifications: openNotifications, openSearch: openSearch, child: page);

  @override
  bool updateShouldNotify(ShellNavigation oldWidget) => false;
}

/// Screens of other modules that open a record by id (registered by those modules).
typedef RecordOpener = Future<void> Function(BuildContext context, int id);

/// Web paths whose module the app has; the rest say they are on the web for now.
final Map<String, Future<void> Function(BuildContext context, Uri uri)> moduleLinks = {};

/// Search hits / links of other modules' records, by search type.
final Map<String, RecordOpener> recordOpeners = {};

/// Opens a web path (a notification's actionUrl, a search hit's url) in the app.
Future<void> openLink(BuildContext context, String url) async {
  final uri = Uri.parse(url);
  final path = uri.path.startsWith('/app/') ? uri.path.substring(4) : uri.path;
  final shell = ShellNavigation.reach(context);
  switch (path) {
    case '/' || '/app' || '/dashboard':
      shell?.select(MobileTab.home);
    case '/current-month' || '/expenses' || '/income' || '/transfers' || '/transactions':
      shell?.openTransactions();
    case '/wallets':
      shell?.select(MobileTab.wallets);
    case '/notifications':
      shell?.openNotifications();
    case '/onboarding':
      Navigator.of(context).pushNamed(AppRoutes.onboarding);
    default:
      final handler = moduleLinks.entries.where((e) => path == e.key || path.startsWith('${e.key}/')).firstOrNull?.value;
      if (handler != null) return handler(context, uri.replace(path: path));
      showProblem(context, context.t('هذه الصفحة متاحة في نسخة الويب حالياً'));
  }
}

/// Opens what a search hit points at: the record itself where the app shows it.
Future<void> openSearchHit(BuildContext context, SearchHit hit) async {
  final repos = Repos.of(context);
  switch (hit.type) {
    case 'income' || 'expense':
      await showTxDetails(context, repos.transactions.fetchRecord(hit.type == 'income' ? TxKind.income : TxKind.expense, hit.id));
    case 'transfer':
      await showTransferDetails(context, hit.id);
    case 'wallet':
      final wallets = await repos.wallets.list();
      final wallet = wallets.where((w) => w.id == hit.id).firstOrNull;
      if (wallet == null || !context.mounted) return;
      final period = ShellNavigation.maybeOf(context)?.period ?? SelectedPeriod();
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WalletDetailScreen(wallet: wallet, period: period)));
    default:
      final opener = recordOpeners[hit.type];
      if (opener != null) return opener(context, hit.id);
      if (context.mounted) await openLink(context, hit.url);
  }
}

/// The period pill: pick any month up to the current one (web PeriodPicker).
Future<void> pickMonth(BuildContext context, SelectedPeriod period) async {
  final now = MonthPeriod.of(DateTime.now());
  var year = period.value.year;
  final picked = await showModalBottomSheet<MonthPeriod>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: context.palette.isDark ? const Color(0xFF12161B) : Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    sheetAnimationStyle: AnimationStyle(duration: context.motion(const Duration(milliseconds: 300)), curve: Motion.easeOutSoft, reverseDuration: context.motion(Motion.medium)),
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setSheet) {
        final p = sheet.palette;
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.paddingOf(sheet).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(tooltip: sheet.t('السنة السابقة'), onPressed: () => setSheet(() => year--), icon: Icon(Directionality.of(sheet) == TextDirection.rtl ? LucideIcons.chevronRight : LucideIcons.chevronLeft)),
                  Expanded(child: Text('$year', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
                  IconButton(
                    tooltip: sheet.t('السنة التالية'),
                    onPressed: year >= now.year ? null : () => setSheet(() => year++),
                    icon: Icon(Directionality.of(sheet) == TextDirection.rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GridView(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 48),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var m = 1; m <= 12; m++)
                    Builder(builder: (sheet) {
                      final month = MonthPeriod(year, m);
                      final future = now.isBefore(month);
                      final selected = month == period.value;
                      final label = sheet.monthLabel(year, m).split(' ').first;
                      return Semantics(
                        selected: selected,
                        button: true,
                        enabled: !future,
                        child: Pressable(
                          onTap: future ? null : () => Navigator.of(sheet).pop(month),
                          haptic: PressHaptic.selection,
                          child: AnimatedContainer(
                            duration: sheet.motion(Motion.fast),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected ? MallyColors.brand600 : (p.isDark ? const Color(0x0AFFFFFF) : p.background),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: selected ? MallyColors.brand600 : (p.isDark ? const Color(0x14FFFFFF) : p.divider)),
                            ),
                            child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: selected ? Colors.white : (future ? p.textFaint : p.text))),
                          ),
                        ),
                      );
                    }),
                ],
              ),
              const SizedBox(height: 12),
              SheetButton(label: sheet.t('الشهر الحالي'), onTap: () => Navigator.of(sheet).pop(now)),
            ],
          ),
        );
      },
    ),
  );
  if (picked != null && picked != period.value) {
    HapticFeedback.selectionClick();
    period.value = picked;
  }
}
