import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../data/auth/auth_repository.dart';
import '../../ui/widgets/form_controls.dart';
import 'widgets/auth_layout.dart';

/// Sign up (web RegisterPage): email, mobile number, password twice; the
/// interface language goes with the account. Then the first-run wizard.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  int _rejections = 0;

  @override
  void dispose() {
    for (final c in [_email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _reject(Map<String, String> errors, [String? message]) {
    HapticFeedback.mediumImpact();
    setState(() {
      _errors = errors;
      _formError = message;
      _phase = ButtonPhase.idle;
      _rejections++;
    });
  }

  Future<void> _submit() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = validateRegister(email: _email.text, phone: _phone.text, password: _password.text, confirmPassword: _confirm.text);
    if (errors.isNotEmpty) return _reject(errors);
    FocusScope.of(context).unfocus();
    setState(() {
      _phase = ButtonPhase.loading;
      _formError = null;
    });
    try {
      final session = await Repos.of(context).auth.register(
            email: _email.text,
            phone: _phone.text,
            password: _password.text,
            confirmPassword: _confirm.text,
            language: context.isEnglish ? 'en' : 'ar',
          );
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(context.motion(const Duration(milliseconds: 380)));
      if (!mounted) return;
      TextInput.finishAutofillContext(shouldSave: !session.isDemo);
      openSignedIn(context, session);
    } on AuthFailure catch (failure) {
      if (mounted) _reject(failure.fieldErrors, failure.message);
    }
  }

  void _clear(String field) {
    if (_errors.containsKey(field) || _formError != null) {
      setState(() {
        _errors = Map.of(_errors)..remove(field);
        _formError = null;
      });
    }
  }

  String? _error(String field) => _errors[field] == null ? null : context.t(_errors[field]!);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AuthLayout(
      onBack: () => Navigator.of(context).maybePop(),
      title: context.t('إنشاء حساب جديد'),
      subtitle: context.t('ابدأ في تنظيم أموالك خلال دقيقة'),
      shake: _rejections,
      form: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: context.motion(Motion.medium),
            curve: Motion.easeOutSoft,
            child: _formError == null ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(bottom: 16), child: FormAlert(message: context.t(_formError!))),
          ),
          MallyTextField(
            label: context.t('البريد الإلكتروني'),
            controller: _email,
            icon: LucideIcons.mail,
            ltr: true,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            error: _error('email'),
            onChanged: (_) => _clear('email'),
          ),
          const SizedBox(height: 16),
          MallyTextField(
            label: context.t('رقم الموبايل'),
            controller: _phone,
            icon: LucideIcons.smartphone,
            ltr: true,
            hint: '01012345678',
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            error: _error('phone'),
            onChanged: (_) => _clear('phone'),
          ),
          const SizedBox(height: 16),
          MallyTextField(
            label: context.t('كلمة المرور'),
            controller: _password,
            icon: LucideIcons.lock,
            password: true,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            error: _error('password'),
            onChanged: (_) => _clear('password'),
          ),
          const SizedBox(height: 6),
          Text(context.t('8 أحرف على الأقل، منها حرف ورقم'), style: TextStyle(fontSize: 12, color: p.textMuted)),
          const SizedBox(height: 14),
          MallyTextField(
            label: context.t('تأكيد كلمة المرور'),
            controller: _confirm,
            icon: LucideIcons.lockKeyhole,
            password: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            error: _error('confirmPassword'),
            onChanged: (_) => _clear('confirmPassword'),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: context.t('إنشاء الحساب'), phase: _phase, onPressed: _submit),
        ],
      ),
      below: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(context.t('لديك حساب بالفعل؟{0}', [' ']), style: TextStyle(fontSize: 14, color: p.textMuted)),
            TextLink(label: context.t('تسجيل الدخول'), onTap: () => Navigator.of(context).maybePop(), strong: true),
          ],
        ),
      ],
    );
  }
}
