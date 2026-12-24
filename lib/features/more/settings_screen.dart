import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../app/routes.dart';
import '../../core/i18n/strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../data/sms/bank_sms_service.dart';
import '../../ui/widgets/feedback.dart';
import '../notifications/notifications_screen.dart';
import '../planning/common.dart';
import '../sms/bank_sms_screen.dart';
import '../smart/uncle_money_screen.dart';
import 'more_screen.dart';

/// «الإعدادات» (from «المزيد»: the gear at its top and its last row): everything that sets the app up rather than
/// being a page of your money, in four sections — the notifications, your data, the app, the account — then the
/// app's version.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    final ok = await confirmAction(context, title: context.t('تسجيل الخروج'), message: context.t('ستحتاج إلى تسجيل الدخول مرة أخرى على هذا الجهاز.'), confirmLabel: context.t('تسجيل الخروج'));
    if (!ok || !context.mounted) return;
    final navigator = Navigator.of(context);
    await Repos.of(context).auth.signOut();
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final settings = SettingsScope.of(context);
    final shell = ShellNavigation.maybeOf(context);
    final signedIn = Repos.of(context).api != null;
    void push(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    List<Widget> rows(List<MoreEntry> entries) => [for (final e in entries) MoreRow(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context))];
    return PlanningScaffold(
      title: context.t('الإعدادات'),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.paddingOf(context).bottom + 24),
        children: [
          MoreSection(title: 'الإشعارات', rows: [
            MoreRow(icon: LucideIcons.bell, label: context.t('الإشعارات'), onTap: shell?.openNotifications ?? () => push(const NotificationsScreen())),
            MoreRow(icon: LucideIcons.bellRing, label: context.t('إعدادات الإشعارات'), onTap: () => push(const NotificationSettingsScreen())),
            ...rows(alertEntries),
            // The direct-download Android build only, signed in (never the demo, Google Play or iPhone).
            if (signedIn)
              ValueListenableBuilder<bool?>(
                valueListenable: BankSms.instance.supported,
                builder: (context, supported, _) => supported == true
                    ? MoreRow(icon: LucideIcons.messageSquareText, label: context.t('رسائل البنك'), hint: context.t('اقتراح العمليات من رسائل البنوك والمحافظ'), onTap: () => push(const BankSmsScreen()))
                    : const SizedBox.shrink(),
              ),
            if (signedIn) MoreRow(icon: LucideIcons.coins, label: context.t('تعليقات عم فلوس'), hint: context.t('تعليق صريح على كل مصروف بعد ما تسجله'), onTap: () => push(const UncleMoneyScreen())),
          ]),
          if (dataEntries.isNotEmpty) MoreSection(title: 'بياناتك', rows: rows(dataEntries)),
          MoreSection(title: 'التطبيق', rows: [
            MoreRow(icon: LucideIcons.languages, label: context.isEnglish ? 'العربية' : 'English', hint: context.t('لغة التطبيق'), onTap: settings.toggleLanguage),
            MoreRow(
              icon: p.isDark ? LucideIcons.sun : LucideIcons.moon,
              label: context.t(p.isDark ? 'المظهر الفاتح' : 'المظهر الداكن'),
              hint: context.t('يتبع إعداد الموبايل حتى تغيّره'),
              onTap: () => settings.toggleTheme(p.isDark ? Brightness.dark : Brightness.light),
            ),
            const AppLockRow(),
          ]),
          MoreSection(title: 'الحساب', rows: [
            ...rows(accountEntries),
            MoreRow(icon: LucideIcons.logOut, label: context.t('تسجيل الخروج'), danger: true, onTap: () => _signOut(context)),
          ]),
          // The last line: which version of the app this is (as on the releases page: «1.0.0 (7)»).
          const AppVersionLine(),
        ],
      ),
    );
  }
}
