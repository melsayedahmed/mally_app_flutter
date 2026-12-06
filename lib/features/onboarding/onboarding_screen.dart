import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/routes.dart';
import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/auth/auth_repository.dart';
import '../../data/notifications/notifications_repository.dart';
import '../../data/onboarding/onboarding_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/states.dart';
import '../auth/widgets/auth_layout.dart';

const _steps = ['مرحباً', 'بياناتك', 'ما تتابعه', 'أرصدتك الحالية', 'الإشعارات', 'جاهز'];

const _countries = [
  ('EG', 'مصر'),
  ('SA', 'السعودية'),
  ('AE', 'الإمارات'),
  ('KW', 'الكويت'),
  ('QA', 'قطر'),
  ('JO', 'الأردن'),
  ('OM', 'عُمان'),
  ('BH', 'البحرين'),
  ('US', 'الولايات المتحدة'),
  ('GB', 'المملكة المتحدة'),
];

const _tracking = [
  ('cash', 'النقدية', 'الكاش والمحافظ', LucideIcons.wallet),
  ('income_expenses', 'الدخل والمصروفات', 'المرتب والمصاريف اليومية', LucideIcons.trendingUp),
  ('gold', 'الذهب', 'المشتريات وقيمتها الحالية', LucideIcons.coins),
  ('certificates', 'الشهادات البنكية', 'العوائد ومواعيد الاستحقاق', LucideIcons.scrollText),
  ('investments', 'الاستثمارات', 'الذهب والشهادات معاً', LucideIcons.landmark),
  ('associations', 'الجمعيات', 'الأقساط ودورك في القبض', LucideIcons.users),
];

/// The first-run wizard (web OnboardingPage): welcome · your details · what you
/// track · starting balances · notifications · ready. Every step is saved by
/// the server, so the wizard resumes where it was left — on any device.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.session});

  final AuthSession? session;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  OnboardingState? _state;
  String? _loadError;
  int _step = 1;
  int _direction = 1;
  bool _busy = false;
  String? _formError;
  Map<String, String> _fieldErrors = const {};

  final _fullName = TextEditingController();
  final _displayName = TextEditingController();
  String _country = 'EG';
  final _picked = <String>{};
  final _cash = TextEditingController();
  final _bank = TextEditingController();
  final _goldGrams = TextEditingController();
  final _goldValue = TextEditingController();
  NotificationPreferences? _prefs;

  OnboardingRepository get _repo => Repos.of(context).onboarding;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    for (final c in [_fullName, _displayName, _cash, _bank, _goldGrams, _goldValue]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final s = await _repo.load();
      if (!mounted) return;
      if (s.completed) return _finish();
      setState(() {
        _state = s;
        _step = s.step.clamp(1, 6);
        _fullName.text = s.fullName ?? '';
        _displayName.text = s.displayName ?? '';
        _country = s.country;
        _picked
          ..clear()
          ..addAll(s.tracking);
      });
    } on OnboardingFailure catch (e) {
      if (mounted) setState(() => _loadError = e.message ?? 'حدث خطأ غير متوقع');
    }
  }

  void _finish() {
    final session = widget.session;
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.dashboard, (_) => false, arguments: session);
  }

  void _go(int step) {
    setState(() {
      _direction = step > _step ? 1 : -1;
      _step = step;
      _formError = null;
      _fieldErrors = const {};
    });
    if (step == 5 && _prefs == null) _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await Repos.of(context).notifications.preferences();
      if (mounted) setState(() => _prefs = prefs);
    } catch (_) {
      // The step still lets the user continue; preferences stay as they are.
    }
  }

  /// Runs a save; on success moves to [next]. Refusals show on the form.
  Future<void> _save(Future<OnboardingState> Function() call, int next) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _formError = null;
      _fieldErrors = const {};
    });
    try {
      final s = await call();
      if (!mounted) return;
      _state = s;
      setState(() => _busy = false);
      _go(next);
    } on OnboardingFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _busy = false;
        _formError = e.message;
        _fieldErrors = e.fields;
      });
    }
  }

  Future<void> _next() async {
    switch (_step) {
      case 1:
        await _save(() => _repo.save(step: 2), 2);
      case 2:
        await _save(() => _repo.save(step: 3, fullName: _fullName.text.trim(), displayName: _displayName.text.trim(), country: _country), 3);
      case 3:
        await _save(() => _repo.save(step: 4, tracking: _picked.toList()), 4);
      case 4:
        if (_state?.initialPositionSaved ?? false) return _save(() => _repo.save(step: 5), 5);
        final errors = <String, String>{
          'cash': ?amountError(_cash.text, required: false),
          'bank': ?amountError(_bank.text, required: false),
          if (_goldGrams.text.trim().isNotEmpty && !RegExp(r'^\d{1,6}(\.\d{1,3})?$').hasMatch(_goldGrams.text.trim())) 'goldGrams': 'أدخل وزناً صحيحاً بالجرام',
          'goldValue': ?amountError(_goldValue.text, required: false),
        };
        if ((_goldGrams.text.trim().isEmpty) != (_goldValue.text.trim().isEmpty)) errors[_goldGrams.text.trim().isEmpty ? 'goldGrams' : 'goldValue'] = 'أدخل وزن الذهب وقيمته معاً';
        if (errors.isNotEmpty) {
          HapticFeedback.mediumImpact();
          return setState(() => _fieldErrors = errors);
        }
        final nothing = [_cash, _bank, _goldGrams, _goldValue].every((c) => c.text.trim().isEmpty);
        if (nothing) return _save(() => _repo.save(step: 5, initialPositionSkipped: true), 5);
        await _save(() async {
          await _repo.saveInitialPosition(cash: _cash.text.trim(), bank: _bank.text.trim(), goldGrams: _goldGrams.text.trim(), goldValue: _goldValue.text.trim());
          return _repo.save(step: 5);
        }, 5);
      case 5:
        final prefs = _prefs;
        await _save(() async {
          if (prefs != null) await Repos.of(context).notifications.savePreferences(prefs);
          return _repo.save(step: 6);
        }, 6);
      case 6:
        if (_busy) return;
        setState(() => _busy = true);
        try {
          await _repo.complete();
          if (mounted) _finish();
        } on OnboardingFailure catch (e) {
          if (mounted) {
            setState(() {
              _busy = false;
              _formError = e.message;
            });
          }
        }
    }
  }

  Future<void> _signOut() async {
    await Repos.of(context).auth.signOut();
    if (mounted) Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_state == null) {
      return Scaffold(
        body: AmbientBackground(
          child: Center(
            child: _loadError == null
                ? const CircularProgressIndicator(strokeWidth: 2.6)
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t('تعذر تحميل البيانات'), description: context.t(_loadError!), actionLabel: context.t('إعادة المحاولة'), onAction: _load),
                  ),
          ),
        ),
      );
    }
    return PopScope(
      canPop: _step == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 1 && !_busy) _go(_step - 1);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: AmbientBackground(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                  child: Row(
                    children: [
                      Expanded(child: Text(context.t('الخطوة {0} من {1}', [_step, _steps.length]), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textMuted))),
                      Text(context.t(_steps[_step - 1]), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text)),
                      Tooltip(
                        message: context.t('تسجيل الخروج'),
                        child: Pressable(onTap: _signOut, semanticLabel: context.t('تسجيل الخروج'), child: SizedBox.square(dimension: 44, child: Icon(LucideIcons.logOut, size: 19, color: p.textMuted))),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      for (var i = 1; i <= _steps.length; i++) ...[
                        if (i > 1) const SizedBox(width: 6),
                        Expanded(
                          child: AnimatedContainer(
                            duration: context.motion(Motion.medium),
                            height: 5,
                            decoration: BoxDecoration(color: i <= _step ? MallyColors.brand500 : (p.isDark ? const Color(0x1FFFFFFF) : MallyColors.slate200), borderRadius: BorderRadius.circular(3)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: context.motion(Motion.medium),
                    switchInCurve: Motion.easeOutSoft,
                    transitionBuilder: (child, a) {
                      final rtl = Directionality.of(context) == TextDirection.rtl;
                      final dx = 0.06 * _direction * (rtl ? -1 : 1);
                      return FadeTransition(opacity: a, child: SlideTransition(position: a.drive(Tween(begin: Offset(dx, 0), end: Offset.zero)), child: child));
                    },
                    child: SingleChildScrollView(
                      key: ValueKey(_step),
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: _body(context))),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_formError != null) ...[FormAlert(message: context.t(_formError!)), const SizedBox(height: 10)],
                      Row(
                        children: [
                          if (_step > 1 && _step < 6) ...[
                            TextLink(label: context.t('السابق'), onTap: () => _busy ? null : _go(_step - 1)),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: PrimaryButton(
                              label: context.t(switch (_step) {
                                1 => 'لنبدأ',
                                4 when !(_state?.initialPositionSaved ?? false) && [_cash, _bank, _goldGrams, _goldValue].every((c) => c.text.trim().isEmpty) => 'تخطي الآن',
                                6 => 'ابدأ استخدام مالي',
                                _ => 'التالي',
                              }),
                              phase: _busy ? ButtonPhase.loading : ButtonPhase.idle,
                              onPressed: _next,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _err(String f) => _fieldErrors[f] == null ? null : context.t(_fieldErrors[f]!);

  Widget _title(String title, String subtitle) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(context.t(title), style: TextStyle(fontSize: 24, height: 1.3, fontWeight: FontWeight.w800, color: p.textStrong))),
        const SizedBox(height: 6),
        Text(context.t(subtitle), style: TextStyle(fontSize: 14, height: 1.6, color: p.textMuted)),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _body(BuildContext context) {
    final p = context.palette;
    switch (_step) {
      case 1:
        return Column(
          children: [
            const SizedBox(height: 12),
            const BrandMark(size: 76),
            const SizedBox(height: 24),
            Text(context.t('أهلاً بك في مالي'), textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.textStrong)),
            const SizedBox(height: 8),
            Text(context.t('دقيقتان لإعداد مساحتك المالية: بياناتك، وما تتابعه، وأرصدتك الحالية.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.7, color: p.textMuted)),
            const SizedBox(height: 24),
            for (final (icon, text) in [
              (LucideIcons.shieldCheck, 'بياناتك خاصة بك ولا يراها غيرك'),
              (LucideIcons.chartPie, 'كل الأرقام تُحسب تلقائياً من عملياتك'),
              (LucideIcons.bellRing, 'تذكيرات بالأقساط والعوائد في وقتها'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassSurface(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [Icon(icon, size: 20, color: p.brandText), const SizedBox(width: 12), Expanded(child: Text(context.t(text), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p.text)))]),
                ),
              ),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _title('بياناتك', 'كيف نناديك؟ كل الحقول اختيارية.'),
            MallyTextField(label: context.t('الاسم الكامل'), controller: _fullName, icon: LucideIcons.userRound, maxLength: 100, autofillHints: const [AutofillHints.name], error: _err('profile.fullName') ?? _err('fullName')),
            const SizedBox(height: 16),
            MallyTextField(label: context.t('اسم العرض'), controller: _displayName, icon: LucideIcons.smile, maxLength: 40, hint: context.t('مثل: أحمد'), error: _err('profile.displayName') ?? _err('displayName')),
            const SizedBox(height: 20),
            ChoiceGroup(
              label: context.t('الدولة'),
              children: [for (final (code, name) in _countries) ChoicePill(label: context.t(name), selected: _country == code, onTap: () => setState(() => _country = code))],
            ),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _title('ما تتابعه', 'اختر ما يهمك؛ يمكنك تغييره لاحقاً.'),
            for (final (key, title, hint, icon) in _tracking)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SelectTile(
                  icon: icon,
                  title: context.t(title),
                  hint: context.t(hint),
                  selected: _picked.contains(key),
                  onTap: () => setState(() => _picked.contains(key) ? _picked.remove(key) : _picked.add(key)),
                ),
              ),
          ],
        );
      case 4:
        if (_state?.initialPositionSaved ?? false) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title('أرصدتك الحالية', 'سجّلنا أرصدتك الافتتاحية.'),
              FormAlert(success: true, message: context.t('تم حفظ أرصدتك الافتتاحية. يمكنك تعديلها من صفحة المحافظ.')),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _title('أرصدتك الحالية', 'كم معك الآن؟ نسجّلها مرة واحدة كأرصدة افتتاحية. اترك ما لا ينطبق فارغاً.'),
            MoneyField(label: context.t('النقدية (الكاش)'), controller: _cash, error: _err('cash'), onChanged: (_) => setState(() {})),
            const SizedBox(height: 16),
            MoneyField(label: context.t('رصيد البنك'), controller: _bank, error: _err('bank'), onChanged: (_) => setState(() {})),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: MallyTextField(
                    label: context.t('الذهب (جرام)'),
                    controller: _goldGrams,
                    ltr: true,
                    hint: '0',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: const [AmountInputFormatter(decimals: 3, maxWhole: 6)],
                    error: _err('goldGrams'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: MoneyField(label: context.t('قيمته الحالية'), controller: _goldValue, error: _err('goldValue'), onChanged: (_) => setState(() {}))),
              ],
            ),
          ],
        );
      case 5:
        final prefs = _prefs;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _title('الإشعارات', 'ما الذي تريد أن نخبرك به؟'),
            if (prefs == null)
              const Shimmer(child: Column(children: [SkeletonBox(height: 56), SizedBox(height: 8), SkeletonBox(height: 56), SizedBox(height: 8), SkeletonBox(height: 56)]))
            else
              GlassSurface(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: NotificationPreferenceList(prefs: prefs, onChanged: (next) => setState(() => _prefs = next)),
              ),
          ],
        );
      default:
        return Column(
          children: [
            const SizedBox(height: 24),
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(color: p.brandSoft, shape: BoxShape.circle),
              child: Icon(LucideIcons.partyPopper, size: 40, color: p.brandText),
            ),
            const SizedBox(height: 20),
            Text(context.t('كل شيء جاهز!'), textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.textStrong)),
            const SizedBox(height: 8),
            Text(context.t('ابدأ بتسجيل أول عملية من زر + في الأسفل.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.7, color: p.textMuted)),
          ],
        );
    }
  }
}

/// The notification switches (web PreferencesForm), grouped: in the app, then by email.
/// Web Push is a browser channel: on the phone it is shown as unavailable.
class NotificationPreferenceList extends StatelessWidget {
  const NotificationPreferenceList({super.key, required this.prefs, required this.onChanged});

  final NotificationPreferences prefs;
  final ValueChanged<NotificationPreferences> onChanged;

  static const _labels = {
    'inAppFinancial': ('تنبيهات مالية', 'الأقساط والسداد والمواعيد'),
    'inAppCertificates': ('الشهادات', 'العوائد والاستحقاقات'),
    'inAppBudget': ('الميزانية', 'عند الاقتراب من الحد أو تجاوزه'),
    'inAppProgress': ('التقدم والتحديات', 'المستويات والتحديات والإنجازات'),
    'inAppGeneral': ('عام', 'أخبار مالي والتحديثات'),
    'emailSecurity': ('رسائل الأمان بالبريد', 'تسجيل دخول جديد وتغيير كلمة المرور'),
    'emailCertificates': ('الشهادات بالبريد', 'العوائد والاستحقاقات'),
    'emailSummaries': ('ملخصات بالبريد', 'ملخص شهري لأموالك'),
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget header(String text) => Padding(padding: const EdgeInsets.only(top: 12, bottom: 2), child: Text(context.t(text), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.textMuted)));
    Widget row(String key) {
      final (title, subtitle) = _labels[key]!;
      final email = key.startsWith('email');
      return ToggleRow(
        title: context.t(title),
        subtitle: context.t(subtitle),
        value: prefs.values[key] ?? false,
        onChanged: email && !prefs.emailAvailable ? null : (v) => onChanged(prefs.copyWith(key, v)),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header('داخل التطبيق'),
        for (final k in ['inAppFinancial', 'inAppCertificates', 'inAppBudget', 'inAppProgress', 'inAppGeneral']) row(k),
        header('البريد الإلكتروني'),
        for (final k in ['emailSecurity', 'emailCertificates', 'emailSummaries']) row(k),
        if (!prefs.emailAvailable) Text(context.t('البريد غير مفعّل على هذا الخادم.'), style: TextStyle(fontSize: 12, color: p.textFaint)),
        const SizedBox(height: 8),
      ],
    );
  }
}
