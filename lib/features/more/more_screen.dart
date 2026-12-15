import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../app/app_lock_gate.dart';
import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../app/routes.dart';
import '../../core/i18n/strings.dart';
import '../../core/security/app_lock.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/account/account_repository.dart';
import '../../data/auth/auth_repository.dart';
import '../../data/sms/bank_sms_service.dart';
import '../../ui/motion/entrance.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/shell/bottom_nav.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/member_photo.dart';
import '../../ui/widgets/surfaces.dart' show DirectionalIcon;
import '../account/account_screens.dart' show AccountScreen;
import '../notifications/notifications_screen.dart';
import '../sms/bank_sms_screen.dart';
import '../smart/uncle_money_screen.dart';

/// An entry of «المزيد»: a module of the app.
class MoreEntry {
  const MoreEntry({required this.icon, required this.label, required this.hint, required this.open});

  final IconData icon;
  final String label;
  final String hint;
  final void Function(BuildContext context) open;
}

/// The obligations modules (loans, debts, cards, installments, associations,
/// recurring) register their entries here.
final List<MoreEntry> obligationEntries = [];

/// Planning and reports (budgets, income planning, payday, calendar & tasks, reports, export) register theirs here.
final List<MoreEntry> planningEntries = [];

/// Wealth & investments (net worth, portfolios, gold, certificates, assets, goals, zakat) register theirs here.
final List<MoreEntry> wealthEntries = [];

/// Financial intelligence (insights, forecast, health, alerts…) register theirs here.
final List<MoreEntry> intelligenceEntries = [];

/// Everyday money beyond the tabs (transfers between wallets).
final List<MoreEntry> dailyEntries = [];

/// Smart & business features (AI assistant, freelance, progress, referrals, life events).
final List<MoreEntry> businessEntries = [];

/// Tools (import, activity log, what's new, help center, guide).
final List<MoreEntry> toolEntries = [];

/// Account & security and the plan (shown above «تسجيل الخروج»).
final List<MoreEntry> accountEntries = [];

/// Settings pages (categories, tags, language and currency, exchange rates, AI clients, privacy), under «الإعدادات».
final List<MoreEntry> settingsEntries = [];

/// «المزيد» (web MoreMenu): search everything, the account, the modules that
/// don't have a tab, the app's settings, and signing out.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, this.session});

  final AuthSession? session;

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
    final s = session;
    Widget section(String title, List<Widget> rows) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(4, 20, 4, 8), child: Semantics(header: true, child: Text(context.t(title), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textMuted)))),
            GlassSurface(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) Padding(padding: const EdgeInsetsDirectional.only(start: 62), child: Divider(height: 1, thickness: 1, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider)),
                  rows[i],
                ],
              ]),
            ),
          ],
        );
    return AmbientBackground(
      child: SafeArea(
        bottom: false,
        child: EntranceScope(
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MallyBottomNav.height + MediaQuery.paddingOf(context).bottom + 36),
            children: [
              Entrance(index: 0, child: Semantics(header: true, child: Text(context.t('المزيد'), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.textStrong)))),
              const SizedBox(height: 12),
              Entrance(
                index: 0,
                child: Pressable(
                  onTap: shell?.openSearch,
                  scale: 0.98,
                  semanticLabel: context.t('بحث'),
                  child: Container(
                    height: 50,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: p.isDark ? const Color(0x0DFFFFFF) : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.isDark ? const Color(0x17FFFFFF) : p.divider)),
                    child: Row(children: [Icon(LucideIcons.search, size: 19, color: p.textFaint), const SizedBox(width: 10), Text(context.t('ابحث في كل سجلاتك'), style: TextStyle(fontSize: 14.5, color: p.textFaint))]),
                  ),
                ),
              ),
              if (s != null) ...[
                const SizedBox(height: 14),
                Entrance(index: 1, child: _ProfileCard(session: s)),
              ],
              if (dailyEntries.isNotEmpty)
                Entrance(
                  index: 2,
                  child: section('فلوسك اليومية', [for (final e in dailyEntries) _Row(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context))]),
                ),
              if (obligationEntries.isNotEmpty)
                Entrance(
                  index: 2,
                  child: section('الالتزامات', [for (final e in obligationEntries) _Row(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context))]),
                ),
              if (planningEntries.isNotEmpty)
                Entrance(
                  index: 3,
                  child: section('التخطيط والتقارير', [for (final e in planningEntries) _Row(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context))]),
                ),
              if (wealthEntries.isNotEmpty)
                Entrance(
                  index: 3,
                  child: section('الثروة والاستثمار', [for (final e in wealthEntries) _Row(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context))]),
                ),
              if (intelligenceEntries.isNotEmpty)
                Entrance(
                  index: 3,
                  child: section('الذكاء المالي', [for (final e in intelligenceEntries) _Row(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context))]),
                ),
              if (businessEntries.isNotEmpty)
                Entrance(
                  index: 3,
                  child: section('أدوات ذكية وأعمال', [for (final e in businessEntries) _Row(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context))]),
                ),
              if (toolEntries.isNotEmpty)
                Entrance(
                  index: 3,
                  child: section('الأدوات والمساعدة', [for (final e in toolEntries) _Row(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context))]),
                ),
              Entrance(
                index: 3,
                child: section('الإعدادات', [
                  _Row(icon: LucideIcons.bell, label: context.t('الإشعارات'), onTap: shell?.openNotifications ?? () {}),
                  _Row(icon: LucideIcons.bellRing, label: context.t('إعدادات الإشعارات'), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationSettingsScreen()))),
                  // The direct-download Android build only, signed in (never the demo, Google Play or iPhone).
                  if (Repos.of(context).api != null)
                    ValueListenableBuilder<bool?>(
                      valueListenable: BankSms.instance.supported,
                      builder: (context, supported, _) => supported == true
                          ? _Row(
                              icon: LucideIcons.messageSquareText,
                              label: context.t('رسائل البنك'),
                              hint: context.t('اقتراح العمليات من رسائل البنوك والمحافظ'),
                              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BankSmsScreen())),
                            )
                          : const SizedBox.shrink(),
                    ),
                  const _AppLockRow(),
                  if (Repos.of(context).api != null)
                    _Row(
                      icon: LucideIcons.coins,
                      label: context.t('عم فلوس'),
                      hint: context.t('تعليق صريح على كل مصروف بعد ما تسجله'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const UncleMoneyScreen())),
                    ),
                  for (final e in settingsEntries) _Row(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context)),
                  _Row(icon: LucideIcons.languages, label: context.isEnglish ? 'العربية' : 'English', hint: context.t('لغة التطبيق'), onTap: settings.toggleLanguage),
                  _Row(
                    icon: p.isDark ? LucideIcons.sun : LucideIcons.moon,
                    label: context.t(p.isDark ? 'المظهر الفاتح' : 'المظهر الداكن'),
                    hint: context.t('يتبع إعداد الموبايل حتى تغيّره'),
                    onTap: () => settings.toggleTheme(p.isDark ? Brightness.dark : Brightness.light),
                  ),
                ]),
              ),
              Entrance(
                index: 4,
                child: section('الحساب', [
                  for (final e in accountEntries) _Row(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context)),
                  _Row(icon: LucideIcons.logOut, label: context.t('تسجيل الخروج'), danger: true, onTap: () => _signOut(context)),
                ]),
              ),
              // The last line of «المزيد»: which version of the app this is (as on the releases page: «1.0.0 (7)»).
              const AppVersionLine(),
            ],
          ),
        ),
      ),
    );
  }
}

/// «قفل التطبيق بالبصمة»: on only after the phone's prompt succeeds, off with a tap. Shown only on a phone that
/// can ask (a screen lock is set); a phone without one has nothing to fall back on.
class _AppLockRow extends StatefulWidget {
  const _AppLockRow();

  @override
  State<_AppLockRow> createState() => _AppLockRowState();
}

class _AppLockRowState extends State<_AppLockRow> {
  Future<bool>? _available;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _available ??= AppLockScope.of(context).available();
  }

  Future<void> _toggle(AppLock lock, bool on) async {
    if (_busy) return;
    setState(() => _busy = true);
    if (on) {
      final why = await lock.turnOn(title: context.t('تشغيل قفل التطبيق'), subtitle: context.t('أكّد إنك صاحب الموبايل'));
      if (mounted) {
        if (why == null) showDone(context, context.t('اتشغل قفل التطبيق: مالي هيطلب البصمة كل ما يتفتح'));
        if (why == 'unavailable') showProblem(context, context.t('اعمل قفل شاشة للموبايل (بصمة أو PIN) الأول'));
      }
    } else {
      await lock.turnOff();
      if (mounted) showDone(context, context.t('اتقفل قفل التطبيق'));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final lock = AppLockScope.of(context);
    final p = context.palette;
    return FutureBuilder<bool>(
      future: _available,
      builder: (context, snap) {
        if (snap.data != true) return const SizedBox.shrink();
        return ValueListenableBuilder<bool>(
          valueListenable: lock.enabled,
          builder: (context, on, _) => MergeSemantics(
            child: Pressable(
              onTap: _busy ? null : () => _toggle(lock, !on),
              scale: 0.985,
              haptic: PressHaptic.selection,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 58),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(children: [
                    Container(width: 36, height: 36, decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(12)), child: Icon(LucideIcons.fingerprintPattern, size: 18, color: p.textMuted)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(context.t('قفل التطبيق بالبصمة'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
                        Text(context.t('يطلب البصمة أو قفل الشاشة لما مالي يتفتح'), style: TextStyle(fontSize: 12, color: p.textMuted)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Switch.adaptive(value: on, onChanged: _busy ? null : (v) => _toggle(lock, v), activeTrackColor: MallyColors.brand600),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.onTap, this.hint, this.danger = false});

  final IconData icon;
  final String label;
  final String? hint;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = danger ? p.expense : p.text;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      haptic: PressHaptic.selection,
      semanticLabel: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(children: [
            Container(width: 36, height: 36, decoration: BoxDecoration(color: danger ? p.expenseSoft : p.neutralSoft, borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 18, color: danger ? p.expense : p.textMuted)),
            const SizedBox(width: 12),
            Expanded(
              child: ExcludeSemantics(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: color)),
                  if (hint != null) Text(hint!, style: TextStyle(fontSize: 12, color: p.textMuted)),
                ]),
              ),
            ),
            if (!danger) Icon(Directionality.of(context) == TextDirection.rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, size: 18, color: p.textFaint),
          ]),
        ),
      ),
    );
  }
}

/// The account at the top of «المزيد»: photo, name, email and plan (free or Pro), as the
/// server has them now; a tap opens «الحساب والأمان» (the profile), and coming back shows any change.
class _ProfileCard extends StatefulWidget {
  const _ProfileCard({required this.session});

  final AuthSession session;

  @override
  State<_ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends State<_ProfileCard> {
  AccountProfile? _profile;
  BillingOverview? _billing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final account = Repos.of(context).parity.account;
    // Each on its own (the demo has neither: the session's name only): a plan that fails to load still leaves the photo, and the other way round.
    account.profile().then((v) => mounted ? setState(() => _profile = v) : null, onError: (_) {});
    account.billing().then((v) => mounted ? setState(() => _billing = v) : null, onError: (_) {});
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AccountScreen()));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = widget.session;
    final a = _profile;
    final b = _billing;
    final name = a?.displayName ?? a?.fullName ?? s.displayName ?? s.fullName ?? s.greetingName;
    final initial = Container(
      alignment: Alignment.center,
      color: p.brandSoft,
      child: Text(name.characters.first.toUpperCase(), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.brandText)),
    );
    final (planLabel, pro) = b == null ? (null, false) : (b.onTrial ? 'تجربة Pro' : (b.isPro ? 'Pro' : 'مجاني'), b.isPro);
    return Pressable(
      onTap: _open,
      scale: 0.985,
      semanticLabel: context.t('الحساب والأمان'),
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          MemberPhoto(path: MemberPhoto.own(a?.avatarVersion), size: 46, fallback: initial),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textStrong)),
              Text(a?.email ?? s.email, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12.5, color: p.textMuted)),
              if (planLabel != null) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(color: pro ? p.warningSoft : p.neutralSoft, borderRadius: BorderRadius.circular(999)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(pro ? LucideIcons.crown : LucideIcons.user, size: 12.5, color: pro ? p.warning : p.textMuted),
                    const SizedBox(width: 4),
                    Text(context.t(planLabel), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: pro ? p.warning : p.textMuted)),
                  ]),
                ),
              ],
            ]),
          ),
          DirectionalIcon(LucideIcons.chevronRight, size: 18, color: p.textFaint),
        ]),
      ),
    );
  }
}

/// «الإصدار 1.0.0 (7)» — the version and build number the release was built with (Android and iPhone).
class AppVersionLine extends StatelessWidget {
  const AppVersionLine({super.key});

  static final Future<PackageInfo?> _info = PackageInfo.fromPlatform().then<PackageInfo?>((i) => i).catchError((_) => null);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FutureBuilder<PackageInfo?>(
      future: _info,
      builder: (context, snap) {
        final i = snap.data;
        if (i == null || i.version.isEmpty) return const SizedBox(height: 24);
        final build = i.buildNumber.isEmpty ? '' : ' (${i.buildNumber})';
        return Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
          child: Text(
            context.t('الإصدار {0}', ['${i.version}$build']),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: p.textFaint),
          ),
        );
      },
    );
  }
}
