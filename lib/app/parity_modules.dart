import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../features/smart/streak_screen.dart';
import '../features/extras/about_screen.dart';
import '../features/account/account_screens.dart';
import '../features/account/plan_screen.dart';
import '../features/freelance/freelance_screens.dart';
import '../features/invest_pro/intel_screens.dart';
import '../features/invest_pro/invest_more_screens.dart';
import '../features/more/more_screen.dart';
import '../features/smart/ai_screen.dart';
import '../features/smart/life_events_screens.dart';
import '../features/smart/progress_screens.dart';
import '../features/transfers/transfers_screen.dart';
import '../features/utilities/import_screens.dart';
import '../features/utilities/utility_screens.dart';
import 'navigation.dart';

/// Wires the modules added for parity with the web app into «المزيد» and the web links.
void registerParityModules() {
  Future<void> push(BuildContext c, Widget screen) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => screen));

  // ---------------------------------------------------------------- everyday money
  dailyEntries.add(MoreEntry(icon: LucideIcons.arrowLeftRight, label: 'التحويلات بين المحافظ', hint: 'كل تحويل حسب الشهر والمحفظة', open: (c) => push(c, const TransfersScreen())));

  // ---------------------------------------------------------------- account
  accountEntries.addAll([
    MoreEntry(icon: LucideIcons.userCog, label: 'الحساب والأمان', hint: 'الاسم والصورة وكلمة المرور والأجهزة', open: (c) => push(c, const AccountScreen())),
    MoreEntry(icon: LucideIcons.crown, label: 'الاشتراك والخطة', hint: 'خطتك وحدودها', open: (c) => push(c, const PlanScreen())),
  ]);
  moduleLinks['/settings'] = (c, uri) async {
    final seg = uri.pathSegments.length >= 2 ? uri.pathSegments[1] : '';
    if (seg == 'account') return push(c, const AccountScreen());
    if (seg == 'about') return push(c, const AboutScreen());
  };
  moduleLinks['/subscription'] = (c, _) async => push(c, const PlanScreen());

  // ---------------------------------------------------------------- advanced investments
  final i = wealthEntries.indexWhere((e) => e.label == 'الاستثمارات');
  wealthEntries.insert(i < 0 ? wealthEntries.length : i + 1, MoreEntry(icon: LucideIcons.brainCircuit, label: 'ذكاء الاستثمار', hint: 'الماسح والمخاطر والأخبار والتقارير والاكتتابات', open: (c) => push(c, const IntelligenceHubScreen())));
  final investments = moduleLinks['/investments'];
  moduleLinks['/investments'] = (c, uri) async {
    final seg = uri.pathSegments.length >= 2 ? uri.pathSegments[1] : '';
    switch (seg) {
      case 'intelligence':
        final sub = uri.pathSegments.length >= 3 ? uri.pathSegments[2] : '';
        return push(c, switch (sub) { 'scanner' => const ScannerScreen(), 'news' => const InvestNewsScreen(), _ => const IntelligenceHubScreen() });
      case 'reports' || 'annual-report':
        return push(c, const AnnualReportScreen());
      case 'rewards':
        return push(c, const InvestRewardsScreen());
      case 'subscriptions' || 'offerings':
        return push(c, const OfferingsScreen());
      case 'rights':
        return push(c, const RightsScreen());
      case 'calendar':
        return push(c, const MarketCalendarScreen());
      case 'market' || 'market-data':
        return push(c, const MarketDataScreen());
    }
    if (investments != null) return investments(c, uri);
  };
  moduleLinks['/strategy-lab'] = (c, _) async => push(c, const StrategyLabScreen());
  moduleLinks['/market-calendar'] = (c, _) async => push(c, const MarketCalendarScreen());
  moduleLinks['/market-data'] = (c, _) async => push(c, const MarketDataScreen());

  // ---------------------------------------------------------------- smart & business
  businessEntries.addAll([
    MoreEntry(icon: LucideIcons.bot, label: 'المساعد الذكي', hint: 'اسأل عن فلوسك', open: (c) => push(c, const AiScreen())),
    MoreEntry(icon: LucideIcons.briefcase, label: 'العمل الحر', hint: 'العملاء والمشاريع والتحصيل', open: (c) => push(c, const FreelanceScreen())),
    MoreEntry(icon: LucideIcons.partyPopper, label: 'المناسبات الكبرى', hint: 'زواج، شقة، سيارة، سفر', open: (c) => push(c, const LifeEventsScreen())),
    MoreEntry(icon: LucideIcons.trophy, label: 'رحلتي المالية', hint: 'المستوى والتحديات والإنجازات ولوحة المتصدرين.', open: (c) => push(c, const ProgressScreen())),
    MoreEntry(icon: LucideIcons.gift, label: 'دعوة الأصدقاء', hint: 'كود الدعوة والمكافآت', open: (c) => push(c, const ReferralsScreen())),
  ]);
  moduleLinks['/ai'] = (c, _) async => push(c, const AiScreen());
  moduleLinks['/ai-assistant'] = (c, _) async => push(c, const AiScreen());
  moduleLinks['/life-events'] = (c, uri) async {
    // «/life-events/7» (the app's own links) or «/life-events?event=7» (the website's, as reminders link to it).
    final id = (uri.pathSegments.length >= 2 ? int.tryParse(uri.pathSegments[1]) : null) ?? int.tryParse(uri.queryParameters['event'] ?? '');
    return push(c, id == null ? const LifeEventsScreen() : LifeEventScreen(id: id));
  };
  moduleLinks['/progress'] = (c, _) async => push(c, const ProgressScreen());
  moduleLinks['/progress/streak'] = (c, _) async => push(c, const StreakScreen());
  moduleLinks['/referrals'] = (c, _) async => push(c, const ReferralsScreen());
  moduleLinks['/freelance'] = (c, uri) async {
    final seg = uri.pathSegments.length >= 3 ? uri.pathSegments[1] : '';
    final id = uri.pathSegments.length >= 3 ? int.tryParse(uri.pathSegments[2]) : null;
    if (seg == 'projects' && id != null) return push(c, ProjectScreen(id: id));
    if (seg == 'clients' && id != null) return push(c, ClientScreen(id: id));
    return push(c, const FreelanceScreen());
  };

  // ---------------------------------------------------------------- tools
  toolEntries.addAll([
    MoreEntry(icon: LucideIcons.fileUp, label: 'استيراد البيانات', hint: 'من ملف Excel أو CSV', open: (c) => push(c, const ImportWizardScreen())),
    MoreEntry(icon: LucideIcons.history, label: 'سجل النشاط', hint: 'الإضافات والتعديلات وأمان الحساب', open: (c) => push(c, const ActivityScreen())),
    MoreEntry(icon: LucideIcons.megaphone, label: 'آخر التحديثات', hint: 'الجديد في مالي', open: (c) => push(c, const UpdatesScreen())),
    MoreEntry(icon: LucideIcons.lifeBuoy, label: 'مركز المساعدة', hint: 'كيف تُحسب الأرقام', open: (c) => push(c, const HelpScreen())),
    MoreEntry(icon: LucideIcons.bookOpen, label: 'دليل الاستخدام', hint: 'شرح كل صفحة وخطواتها', open: (c) => push(c, const GuideScreen())),
    MoreEntry(icon: LucideIcons.info, label: 'عن المنصة', hint: 'من صمّم «مالي» وطوّره', open: (c) => push(c, const AboutScreen())),
  ]);
  moduleLinks['/imports'] = (c, _) async => push(c, const ImportWizardScreen());
  moduleLinks['/activity'] = (c, _) async => push(c, const ActivityScreen());
  moduleLinks['/updates'] = (c, _) async => push(c, const UpdatesScreen());
  moduleLinks['/help'] = (c, _) async => push(c, const HelpScreen());
  moduleLinks['/guide'] = (c, uri) async => push(c, GuideScreen(topicId: uri.pathSegments.length >= 2 ? uri.pathSegments[1] : null));
}
