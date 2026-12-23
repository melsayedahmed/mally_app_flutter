import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../features/extras/ai_clients_screen.dart';
import '../features/extras/clouds_screens.dart';
import '../features/extras/corporate_actions_screens.dart';
import '../features/extras/currency_screens.dart';
import '../features/extras/gold_report_screen.dart';
import '../features/extras/intelligence_settings_screen.dart';
import '../features/extras/master_data_screens.dart';
import '../features/extras/privacy_screen.dart';
import '../features/freelance/freelance_screens.dart';
import '../features/more/more_screen.dart';
import 'navigation.dart';

/// Wires the pages that were on the website only into «المزيد» and the website's links:
/// categories and income sources, transaction tags, language and currency, exchange rates,
/// AI clients, the privacy policy, savings clouds, corporate actions, the gold report,
/// intelligence settings and freelance payments.
void registerExtraModules() {
  Future<void> push(BuildContext c, Widget screen) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => screen));

  // «الإعدادات» → «بياناتك» starts with these (import, export and the activity log follow).
  dataEntries.insertAll(0, [
    MoreEntry(icon: LucideIcons.tags, label: 'تصنيفاتك ومصادر دخلك', hint: 'تصنيفات المصروفات ومصادر الدخل', open: (c) => push(c, const MasterDataScreen())),
    MoreEntry(icon: LucideIcons.tag, label: 'وسوم العمليات', hint: 'وسوم ملوّنة لتنظيم الدخل والمصروفات', open: (c) => push(c, const TransactionTagsScreen())),
    MoreEntry(icon: LucideIcons.coins, label: 'العملات وأسعار الصرف', hint: 'عملة الحساب والأسعار التلقائية', open: (c) => push(c, const LanguageCurrencyScreen(language: false))),
  ]);
  // «الحساب»: after the account and the plan.
  final plan = accountEntries.indexWhere((e) => e.label == 'الاشتراك والخطة');
  accountEntries.insertAll(plan < 0 ? accountEntries.length : plan + 1, [
    MoreEntry(icon: LucideIcons.bot, label: 'عملاء الذكاء الاصطناعي (MCP)', hint: 'Claude و ChatGPT و Cursor و VS Code', open: (c) => push(c, const AiClientsScreen())),
    MoreEntry(icon: LucideIcons.shieldCheck, label: 'سياسة الخصوصية', hint: 'كيف نحمي بياناتك', open: (c) => push(c, const PrivacyPolicyScreen())),
  ]);

  // «الثروة»: the savings clouds after the certificates (the corporate actions are inside «الاستثمارات»).
  final i = wealthEntries.indexWhere((e) => e.label == 'الشهادات والودائع');
  wealthEntries.insert(i < 0 ? wealthEntries.length : i + 1, MoreEntry(icon: LucideIcons.cloud, label: 'سحابات الادخار', hint: 'أرصدة باسم تنمو بعائد سنوي تحدده', open: (c) => push(c, const CloudsScreen())));

  // The website's addresses (guide links, notifications).
  final settings = moduleLinks['/settings'];
  moduleLinks['/settings'] = (c, uri) async {
    final seg = uri.pathSegments.length >= 2 ? uri.pathSegments[1] : '';
    switch (seg) {
      case 'categories' || 'statuses':
        return push(c, const MasterDataScreen());
      case 'income-sources':
        return push(c, const MasterDataScreen(incomeSources: true));
      case 'transaction-tags':
        return push(c, const TransactionTagsScreen());
      case 'preferences':
        return push(c, uri.fragment == 'exchange-rates' ? const ExchangeRatesScreen() : const LanguageCurrencyScreen());
      case 'ai-clients':
        return push(c, const AiClientsScreen());
    }
    if (settings != null) return settings(c, uri);
  };
  moduleLinks['/privacy'] = (c, _) async => push(c, const PrivacyPolicyScreen());
  final investments = moduleLinks['/investments'];
  moduleLinks['/investments'] = (c, uri) async {
    final seg = uri.pathSegments.length >= 2 ? uri.pathSegments[1] : '';
    final sub = uri.pathSegments.length >= 3 ? uri.pathSegments[2] : '';
    if (seg == 'clouds') return push(c, const CloudsScreen());
    if (seg == 'actions') return push(c, const CorporateActionsScreen());
    if (seg == 'intelligence' && sub == 'settings') return push(c, const IntelligenceSettingsScreen());
    if (investments != null) return investments(c, uri);
  };
  final gold = moduleLinks['/gold'];
  moduleLinks['/gold'] = (c, uri) async {
    if (uri.pathSegments.length >= 2 && uri.pathSegments[1] == 'report') return push(c, GoldReportScreen(metal: uri.queryParameters['metal'] == 'silver' ? 'silver' : 'gold'));
    if (gold != null) return gold(c, uri);
  };
  final freelance = moduleLinks['/freelance'];
  moduleLinks['/freelance'] = (c, uri) async {
    if (uri.pathSegments.length >= 2 && uri.pathSegments[1] == 'payments') return push(c, const FreelanceScreen(initialTab: 3));
    if (freelance != null) return freelance(c, uri);
  };
}
