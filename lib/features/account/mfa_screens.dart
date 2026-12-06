import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/account/account_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../parity/parity_kit.dart';
import '../planning/common.dart';
import '../wealth/kit.dart';

/// «التحقق بخطوتين» (web MfaCard): on or off, recovery codes left; turn it on
/// (password → the key for the authenticator app → a first code → the
/// recovery codes, shown once), off, or get new recovery codes.
class MfaScreen extends StatelessWidget {
  const MfaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.account;
    return PlanningScaffold(
      title: context.t('التحقق بخطوتين'),
      body: ServerView<MfaStatus>(
        load: repo.mfa,
        builder: (context, m, _) {
          final p = context.palette;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            GlassSurface(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Icon(m.enabled ? LucideIcons.shieldCheck : LucideIcons.shieldOff, size: 30, color: m.enabled ? p.income : p.textFaint),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.t(m.enabled ? 'مفعّل' : 'غير مفعّل'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong)),
                    Text(
                      m.enabled && m.enabledAt != null ? context.t('مفعّل منذ {0}. رموز الاسترداد المتبقية: {1}.', [context.longDate(m.enabledAt!), m.recoveryCodesLeft]) : context.t('رمز من تطبيق المصادقة على هاتفك مع كلمة المرور عند كل تسجيل دخول'),
                      style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted),
                    ),
                  ]),
                ),
              ]),
            ),
            if (m.required && !m.enabled) ...[const SizedBox(height: 10), InfoCard(text: context.t('حسابك حساب مدير: صفحات الإدارة تحتاج تفعيل التحقق بخطوتين.'), icon: LucideIcons.triangleAlert, tone: p.warning)],
            const SizedBox(height: 16),
            if (!m.enabled)
              PrimaryButton(label: context.t('تفعيل التحقق بخطوتين'), icon: LucideIcons.shieldCheck, onPressed: () => openForm(context, const MfaEnableScreen()))
            else ...[
              PrimaryButton(label: context.t('إنشاء رموز جديدة'), icon: LucideIcons.keyRound, onPressed: () => openForm(context, const MfaFactorScreen(disable: false))),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                icon: Icon(LucideIcons.shieldOff, size: 17, color: p.expense),
                label: Text(context.t('إيقاف التحقق بخطوتين'), style: TextStyle(color: p.expense)),
                onPressed: () => openForm(context, const MfaFactorScreen(disable: true)),
              ),
            ],
          ]);
        },
      ),
    );
  }
}

/// Turning it on: the password, then the key and a first code, then the recovery codes.
class MfaEnableScreen extends StatefulWidget {
  const MfaEnableScreen({super.key});

  @override
  State<MfaEnableScreen> createState() => _MfaEnableScreenState();
}

class _MfaEnableScreenState extends State<MfaEnableScreen> with FormStateKit {
  final _password = TextEditingController();
  final _code = TextEditingController();
  ({String secret, String uri})? _setup;
  List<String>? _codes;

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _step(Future<void> Function() call) async {
    if (phase != ButtonPhase.idle) return;
    setState(() => phase = ButtonPhase.loading);
    try {
      await call();
      if (mounted) setState(() => phase = ButtonPhase.idle);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      setState(() {
        phase = ButtonPhase.idle;
        errors = e.fields;
        formError = e.fields.isEmpty ? e.message : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    final repo = repos.parity.account;
    final codes = _codes;
    if (codes != null) {
      return FormPage(
        title: context.t('رموز الاسترداد'),
        saveLabel: context.t('حفظتها'),
        onSave: () {
          repos.changed();
          Navigator.of(context).pop(context.t('تم تفعيل التحقق بخطوتين'));
        },
        children: [RecoveryCodes(codes: codes)],
      );
    }
    final s = _setup;
    if (s == null) {
      return FormPage(
        title: context.t('تفعيل التحقق بخطوتين'),
        saveLabel: context.t('متابعة'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_password.text.isEmpty) 'password': 'هذا الحقل مطلوب'})) return;
          _step(() async {
            final r = await repo.mfaSetup(_password.text);
            if (mounted) setState(() => _setup = r);
          });
        },
        children: [
          MallyTextField(label: context.t('كلمة المرور الحالية'), controller: _password, password: true, error: err('password'), onChanged: (_) => touch()),
        ],
      );
    }
    final p = context.palette;
    return FormPage(
      title: context.t('تفعيل التحقق بخطوتين'),
      saveLabel: context.t('تفعيل'),
      phase: phase,
      dirty: true,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        if (invalid({if (!RegExp(r'^\d{6}$').hasMatch(_code.text.trim())) 'code': 'أدخل الرمز المكوّن من 6 أرقام الذي يظهر في التطبيق.'})) return;
        _step(() async {
          final r = await repo.mfaEnable(_code.text.trim());
          if (mounted) setState(() => _codes = r);
        });
      },
      children: [
        Text(context.t('افتح تطبيق المصادقة على هاتفك واختر إضافة حساب بمفتاح الإعداد (أو افتح الرابط من الهاتف).'), style: TextStyle(fontSize: 13, height: 1.6, color: p.textMuted)),
        const SizedBox(height: 12),
        GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(context.t('مفتاح الإعداد:'), style: TextStyle(fontSize: 12, color: p.textMuted)),
            const SizedBox(height: 4),
            SelectableText(s.secret, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: p.textStrong, fontFamily: 'monospace')),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              TextButton.icon(onPressed: () => copyText(context, s.secret), icon: const Icon(LucideIcons.copy, size: 16), label: Text(context.t('نسخ'))),
              TextButton.icon(onPressed: () => openExternal(context, s.uri), icon: const Icon(LucideIcons.externalLink, size: 16), label: Text(context.t('فتح في تطبيق المصادقة'))),
            ]),
          ]),
        ),
        FormSection(child: MallyTextField(label: context.t('رمز التحقق'), controller: _code, ltr: true, keyboardType: TextInputType.number, maxLength: 6, error: err('code'), onChanged: (_) => touch())),
      ],
    );
  }
}

/// Turning it off, or new recovery codes: the password and a code (or a recovery code).
class MfaFactorScreen extends StatefulWidget {
  const MfaFactorScreen({super.key, required this.disable});

  final bool disable;

  @override
  State<MfaFactorScreen> createState() => _MfaFactorScreenState();
}

class _MfaFactorScreenState extends State<MfaFactorScreen> with FormStateKit {
  final _password = TextEditingController();
  final _code = TextEditingController();
  List<String>? _codes;

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    final codes = _codes;
    if (codes != null) {
      return FormPage(title: context.t('رموز استرداد جديدة'), saveLabel: context.t('حفظتها'), onSave: () => Navigator.of(context).pop(context.t('تم الحفظ')), children: [RecoveryCodes(codes: codes)]);
    }
    final title = context.t(widget.disable ? 'إيقاف التحقق بخطوتين' : 'رموز استرداد جديدة');
    return FormPage(
      title: title,
      saveLabel: context.t(widget.disable ? 'إيقاف' : 'إنشاء رموز جديدة'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: () async {
        if (invalid({if (_password.text.isEmpty) 'password': 'هذا الحقل مطلوب', if (_code.text.trim().isEmpty) 'code': 'هذا الحقل مطلوب'})) return;
        final typed = _code.text.trim();
        final six = RegExp(r'^\d{6}$').hasMatch(typed);
        final code = six ? typed : null;
        final recovery = six ? null : typed;
        if (widget.disable) {
          return submit(() => repos.parity.account.mfaDisable(password: _password.text, code: code, recoveryCode: recovery), 'تم إيقاف التحقق بخطوتين');
        }
        setState(() => phase = ButtonPhase.loading);
        try {
          final r = await repos.parity.account.mfaNewRecoveryCodes(password: _password.text, code: code, recoveryCode: recovery);
          repos.changed();
          if (mounted) setState(() => (_codes = r, phase = ButtonPhase.idle));
        } on WriteFailure catch (e) {
          if (mounted) setState(() => (phase = ButtonPhase.idle, errors = e.fields, formError = e.fields.isEmpty ? e.message : null));
        }
      },
      children: [
        MallyTextField(label: context.t('كلمة المرور الحالية'), controller: _password, password: true, error: err('password'), onChanged: (_) => touch()),
        FormSection(child: MallyTextField(label: context.t('رمز التحقق أو رمز استرداد'), controller: _code, ltr: true, error: err('code') ?? err('recoveryCode'), onChanged: (_) => touch())),
      ],
    );
  }
}

/// The recovery codes, shown once: copy them all.
class RecoveryCodes extends StatelessWidget {
  const RecoveryCodes({super.key, required this.codes});

  final List<String> codes;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InfoCard(text: context.t('احفظ رموز الاسترداد في مكان آمن الآن: لن تظهر مرة أخرى. كل رمز يعمل مرة واحدة إذا فقدت هاتفك.'), icon: LucideIcons.triangleAlert, tone: p.warning),
      const SizedBox(height: 12),
      GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Wrap(spacing: 14, runSpacing: 8, children: [
          for (final c in codes) SelectableText(c, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: p.textStrong)),
        ]),
      ),
      const SizedBox(height: 8),
      TextButton.icon(onPressed: () => copyText(context, codes.join('\n')), icon: const Icon(LucideIcons.copy, size: 16), label: Text(context.t('نسخ'))),
    ]);
  }
}
