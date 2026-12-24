import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../app/app_lock_gate.dart';
import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/i18n/strings.dart';
import '../../core/security/app_lock.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/account/account_repository.dart';
import '../../data/auth/auth_repository.dart';
import '../../ui/motion/entrance.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/shell/bottom_nav.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/member_photo.dart';
import '../../ui/widgets/surfaces.dart' show DirectionalIcon;
import '../account/account_screens.dart' show AccountScreen;
import 'settings_screen.dart';

/// An entry of «المزيد»: a page of the app.
class MoreEntry {
  const MoreEntry({required this.icon, required this.label, required this.hint, required this.open});

  final IconData icon;
  final String label;
  final String hint;
  final void Function(BuildContext context) open;
}

// «المزيد» is «العمليات» on top, five sections of pages, then «الإعدادات» (its own page: notifications, your data,
// the app, the account). A page reached from another one (forecast and health in «التحليل», investment intelligence and corporate
// actions in «الاستثمارات», net liquidity in «صافي الثروة», the transfers on the wallets tab) has no row of its own.

/// Above the sections: «العمليات», opened every day (its place on the bottom bar went to the wallets).
final List<MoreEntry> dailyEntries = [];

/// «الالتزامات»: credit cards, installment plans, loans and debts, associations, recurring transactions.
final List<MoreEntry> obligationEntries = [];

/// «التخطيط»: the budget, payday, income planning, the calendar, life events.
final List<MoreEntry> planningEntries = [];

/// «الثروة»: net worth, investments, gold and silver, certificates, savings clouds, assets, goals, zakat.
final List<MoreEntry> wealthEntries = [];

/// «التقارير والتحليل»: the reports and «التحليل» (summary, forecast, health).
final List<MoreEntry> analysisEntries = [];

/// «تاني»: freelance work, the financial journey, inviting friends, help.
final List<MoreEntry> otherEntries = [];

/// «الإعدادات» → «الإشعارات»: pages beside the notifications and their settings (the smart alerts).
final List<MoreEntry> alertEntries = [];

/// «الإعدادات» → «بياناتك»: categories, tags, currencies and rates, import, export, the activity log.
final List<MoreEntry> dataEntries = [];

/// «الإعدادات» → «الحساب»: the account, the plan, AI clients, privacy, what's new, about (above «تسجيل الخروج»).
final List<MoreEntry> accountEntries = [];

/// «المزيد» (web MoreMenu): search everything, the account, «العمليات», the other pages that don't have a tab in five
/// sections, and the way to «الإعدادات» (the gear at the top and the last row).
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, this.session});

  final AuthSession? session;

  /// «الإعدادات», with the shell's ways (the notifications open as from the bell).
  static void openSettings(BuildContext context) {
    final shell = ShellNavigation.maybeOf(context);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => shell == null
          ? const SettingsScreen()
          : shell.around(const SettingsScreen()),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shell = ShellNavigation.maybeOf(context);
    final s = session;
    List<Widget> rows(List<MoreEntry> entries) => [for (final e in entries) MoreRow(icon: e.icon, label: context.t(e.label), hint: context.t(e.hint), onTap: () => e.open(context))];
    final sections = <(String?, List<MoreEntry>)>[
      (null, dailyEntries),
      ('الالتزامات', obligationEntries),
      ('التخطيط', planningEntries),
      ('الثروة', wealthEntries),
      ('التقارير والتحليل', analysisEntries),
      ('تاني', otherEntries),
    ];
    return AmbientBackground(
      child: SafeArea(
        bottom: false,
        child: EntranceScope(
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MallyBottomNav.height + MediaQuery.paddingOf(context).bottom + 36),
            children: [
              Entrance(
                index: 0,
                child: Row(children: [
                  Expanded(child: Semantics(header: true, child: Text(context.t('المزيد'), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.textStrong)))),
                  Tooltip(
                    message: context.t('الإعدادات'),
                    child: Pressable(
                      onTap: () => openSettings(context),
                      scale: 0.9,
                      haptic: PressHaptic.selection,
                      semanticLabel: context.t('الإعدادات'),
                      child: Container(width: 44, height: 44, decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(14)), child: Icon(LucideIcons.settings, size: 21, color: p.textMuted)),
                    ),
                  ),
                ]),
              ),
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
              for (var i = 0; i < sections.length; i++)
                if (sections[i].$2.isNotEmpty) Entrance(index: 2 + (i > 1 ? 1 : 0), child: MoreSection(title: sections[i].$1, rows: rows(sections[i].$2))),
              Entrance(
                index: 4,
                child: MoreSection(rows: [
                  MoreRow(icon: LucideIcons.settings, label: context.t('الإعدادات'), hint: context.t('الإشعارات وبياناتك واللغة والحساب'), onTap: () => openSettings(context)),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A titled group of rows on one glass card (a section of «المزيد» or of «الإعدادات»); no title: the card alone.
class MoreSection extends StatelessWidget {
  const MoreSection({super.key, this.title, required this.rows});

  final String? title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(padding: const EdgeInsets.fromLTRB(4, 20, 4, 8), child: Semantics(header: true, child: Text(context.t(title!), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textMuted))))
        else
          const SizedBox(height: 20),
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
  }
}

/// «قفل التطبيق بالبصمة»: on only after the phone's prompt succeeds, off with a tap. Shown only on a phone that
/// can ask (a screen lock is set); a phone without one has nothing to fall back on.
class AppLockRow extends StatefulWidget {
  const AppLockRow({super.key});

  @override
  State<AppLockRow> createState() => _AppLockRowState();
}

class _AppLockRowState extends State<AppLockRow> {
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

class MoreRow extends StatelessWidget {
  const MoreRow({super.key, required this.icon, required this.label, required this.onTap, this.hint, this.danger = false});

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
